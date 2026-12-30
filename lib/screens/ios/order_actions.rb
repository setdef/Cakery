# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "cake_view"
require_relative "draft_sheet"
require_relative "customer_fields"
require_relative "order_fields"

module Bakery
  module IOS
    # What somebody can do with an order, wherever it shows: open it, move it along, ask
    # for its menu, swipe its row, and drag it.
    class OrderActions
      def initialize(counter, tabs)
        @counter = counter
        @tabs = tabs
      end

      # Lets go of the screens. The blocks of rows and menus that UIKit still has hold this.
      def let_go = @counter = @tabs = nil

      # An order as it stands, all that somebody asks about it, and its photo, or nil once it is gone.
      def order(number) = Kit.looked(@counter.house.order(number))
      def page(number) = Kit.looked(@counter.house.order_page(number))
      def photo(number) = Kit.looked(@counter.house.photo(number))
      # Its controller, to tell what somebody does with it.
      def with(number) = @counter.house.order(number)&.first
      def open(number) = @tabs.open(number)
      def edit_customer(id) = @counter.house.customer_form(id)&.then { |form| @tabs.present(DraftSheet.for(@counter.house, form, CustomerFields, @counter.help)) }
      def order_for(customer) = @tabs.new_order(customer:)
      def show_off(number) = @tabs.edit_showpiece(like: number)
      def edit(number) = @tabs.present(DraftSheet.for(@counter.house, @counter.house.draft(number), OrderFields, @counter.help))

      # Moves an order on. A question about it points at the `source`.
      def advance(number, source)
        controller, question = @counter.house.moving_on(number)
        controller&.advance
        ask_or_feel(controller, question, source) if question
      end

      # Asks what there is to ask, until the order has moved on or somebody leaves it.
      def ask_or_feel(controller, question, source)
        return felt unless question.title

        choices = question.choices.map do |said, title|
          Kit.choice(title) do
            controller.answer(said)
            ask_or_feel(controller, question, source)
          end
        end
        return Kit.ask(question.title, source, @tabs.front, question.leave, *choices) unless question.grave

        @tabs.front.present_view_controller(Kit.question(question.title, question.text, Kit.leaving(question.leave), *choices), animated: true, completion: nil)
      end

      def cancel(number, source)
        Kit.ask(cancellation(number).question, source, @tabs.front, Named[:orders, :keep_order],
          Kit.choice(Named[:orders, :cancel_order], destructive: true) { done { with(number)&.cancel } },
          Kit.choice(Named[:orders, :cancel_with_another_fee], destructive: true) { ask_fee(number) })
      end

      # Whether there is something to forget about the customer of an order.
      def forgettable?(number) = forgetting_of(number).possible

      # What a menu has for the pickup's event: a way to add it to a calendar, why there is none, or
      # nothing once no pickup is to come.
      def calendar(number)
        event = Kit.looked(@counter.house.pickup_event(number))
        entry = event.entry
        why = event.hindrance
        return [] unless entry || why

        [Kit.action(Named[:orders, :add_to_calendar], "calendar.badge.plus", disabled: !entry, &adding(entry)).tap { |action| action.subtitle = why if why }]
      end

      # UIKit has the block of an action as long as that, and a block every variable of the method that made
      # it. So none is made where an action is one.
      def adding(entry) = ->(_action) { add_to_calendar(entry) }

      # EventKit is loaded once somebody asks for it.
      def add_to_calendar(entry)
        require_relative "pickup_editing"
        (@pickup = PickupEditing.new(@tabs.front)).show(entry)
      end

      def forget(number) = forgetting_of(number).customer&.then { |customer| forget_customer(customer) }

      # Asks first, since nothing undoes it. While a cake of theirs is still to come, it says so instead.
      def forget_customer(customer)
        controller, forgetting = @counter.house.forgetting
        controller.look(customer)
        waits = forgetting.waits
        return @tabs.front.present_view_controller(Kit.question(waits.title, waits.text, Kit.leaving(Named[:orders, :ok])), animated: true, completion: nil) if waits

        choice = Kit.choice(forgetting.act, destructive: true, &saying_yes(controller, customer))
        @tabs.front.present_view_controller(Kit.question(forgetting.question.title, forgetting.question.text, Kit.leaving(Named[:orders, :keep]), choice), animated: true, completion: nil)
      end

      def saying_yes(controller, customer) = -> { done { controller.forget(customer) } }

      # What there is to say of the customer of an order before they are forgotten.
      def forgetting_of(number)
        controller, forgetting = @counter.house.forgetting
        controller.look_at_order(number)
        forgetting
      end

      def reinstate(number) = done { with(number)&.reinstate }

      # Takes what a customer owes, or a part of it, or gives back what the bakery owes them.
      def pay(number)
        controller, order = @counter.house.order(number)
        controller.look
        # What somebody was asked for is what counts, also when another device took the money meanwhile.
        back = order.gives_back
        Kit.ask_amount(@tabs.front, order.settling, order.owed_words, order.owed, order.settling) do |dollars|
          controller.settle(dollars, back)
          felt unless order.refusal
        end
      end

      # Only what somebody can do now, as a context menu has it. Whoever may only look has the cake and
      # their own calendar.
      def menu(number, source)
        order = order(number)
        return Kit.menu("", calendar(number)) unless order.may_change
        return canceled_menu(order) if order.canceled

        Kit.menu("", [
          *(Kit.action(order.act, "arrow.right.circle") { advance(number, source) } unless order.hindrance),
          Kit.action(Named[:orders, :edit], "pencil") { self.edit(number) },
          *cake_answers(number),
          *calendar(number),
          *(Kit.action(order.paid_act, "dollarsign.circle") { mark_as_paid(number, !order.paid) } if order.payable),
          Kit.action(Named[:orders, :cancel_order], "trash", destructive: true) { cancel(number, source) }
        ])
      end

      # The menu that a long press opens, with the cake above it.
      def context_menu(number, source)
        preview = -> { CakePreview.for(order(number).line.look) }
        C::UIContextMenuConfiguration.configuration_with_identifier(number.to_s, preview_provider: preview) { |_suggested| menu(number, source) }
      end

      def mark_as_paid(number, paid) = with(number)&.mark_as_paid(paid)

      # What somebody can say of its cake in the oven, for the menu of the order's screen.
      def cake_answers(number) = order(number).answers.map { |answer, title| Kit.action(title, "oven") { done { with(number)&.answer(answer) } } }

      # What a swipe to the left offers.
      def swipe(number, source)
        order = order(number)
        return unless order.may_change
        return swiped([contextual(Named[:orders, :reinstate], "arrow.uturn.backward", C::UIContextualActionStyleNormal) { reinstate(number) }]) if order.canceled

        swiped([contextual(Named[:orders, :cancel], "trash", C::UIContextualActionStyleDestructive) { cancel(number, source) }, contextual(Named[:orders, :edit], "pencil", C::UIContextualActionStyleNormal) { edit(number) }])
      end

      # What a swipe to the right offers.
      def swipe_on(number, source)
        order = order(number)
        return if order.hindrance

        swiped([contextual(order.short_act, "arrow.right.circle", C::UIContextualActionStyleNormal) { advance(number, source) }.tap { |on| on.background_color = C::UIColor.system_green_color }])
      end

      # The order as something to drag: to other apps it is a text, and to the oven and
      # the days of this one, its number.
      def dragged(number)
        item = C::UIDragItem.alloc.init_with_item_provider(C::NSItemProvider.alloc.init_with_object(order(number).line.as_text))
        item.local_object = number
        item
      end

      private

      def canceled_menu(order)
        Kit.menu("", [Kit.action(order.cancel_act, "arrow.uturn.backward") { reinstate(order.id) }, *(Kit.action(order.settling, "dollarsign.circle") { pay(order.id) } if order.open), Kit.action(Named[:orders, :change_the_fee], "pencil") { ask_fee(order.id) }])
      end

      def cancellation(number) = Kit.looked(@counter.house.cancellation(number))

      # The fee that somebody enters cancels the order, or changes what a canceled one costs.
      def ask_fee(number)
        asked = cancellation(number)
        Kit.ask_amount(@tabs.front, asked.title, asked.text, asked.fee, asked.done) { |fee| done { with(number)&.cancel(fee) } }
      end

      # Somebody feels that it is done.
      def done
        yield
        felt
      end

      def felt = C::UINotificationFeedbackGenerator.new.notification_occurred(C::UINotificationFeedbackTypeSuccess)

      def contextual(title, symbol, style, &act)
        C::UIContextualAction.contextual_action_with_style(style, title:, &swiping(act)).tap { |action| action.image = Kit.symbol(symbol) }
      end

      def swiping(act)
        lambda do |_action, _view, finished|
          act.call
          finished.call(true)
        end
      end

      # A swipe that goes on across the whole row does nothing, since it can be a slip.
      def swiped(actions)
        swipe = C::UISwipeActionsConfiguration.configuration_with_actions(actions)
        swipe.performs_first_action_with_full_swipe = false
        swipe
      end
    end

    # The cake that shows above an order's menu.
    class CakePreview < C::UIViewController
      def self.for(cake)
        new.tap do |preview|
          Kit.fill(preview.view, CakeView.for(cake), margin: 16.0)
          preview.view.background_color = C::UIColor.system_background_color
          preview.preferred_content_size = C::CGSize[260, 260]
        end
      end
    end
  end
end
