# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "screen"
require_relative "order_facts"

module Bakery
  module IOS
    # An order to read, with a button for what comes next.
    class OrderScreen < C::UITableViewController
      include Screen

      attr_accessor :number, :actions

      def self.for(counter, actions, number)
        alloc.init_with_style(C::UITableViewStyleInsetGrouped).tap do |screen|
          screen.counter = counter
          screen.actions = actions
          screen.number = number
        end
      end

      def view_did_load
        super
        navigation_item.large_title_display_mode = C::UINavigationItemLargeTitleDisplayModeNever
        @facts = OrderFacts.new(number, actions)
        table_view.data_source = @facts
        table_view.allows_selection = false
        table_view.cell_layout_margins_follow_readable_width = true
        register_for_trait_changes([C::UITraitVerticalSizeClass, C::UITraitPreferredContentSizeCategory], with_action: :show_again)
        refresh
      end

      def let_go
        super
        @facts.let_go
      end

      # The views in the screen have the new size a moment later than the screen.
      def show_again = C.on_main_async { refresh }

      def refresh(what = :orders)
        return if what == :pantry
        order = actions.order(number) or return leave

        navigation_item.right_bar_button_items = [*(changing(edit_button) unless order.canceled), more_button, undo_button]
        table_view.reload_data
      end

      private

      def edit_button = C::UIBarButtonItem.alloc.init_with_title(Named[:orders, :edit], style: C::UIBarButtonItemStylePlain, target: self, action: :edit)

      def more_button
        button = C::UIBarButtonItem.alloc.init_with_image(Kit.symbol("ellipsis"), style: C::UIBarButtonItemStylePlain, target: nil, action: nil)
        button.accessibility_label = Named[:orders, :more]
        button.menu = OrderMenu.new(C::WeakRef.new(self), C::WeakRef.new(button), actions, number).menu(actions.order(number))
        button
      end

      public

      # The order as a text and a picture, for whoever somebody sends it to, or a printer.
      def share(button)
        line = actions.order(number).line
        sheet = C::UIActivityViewController.alloc.init_with_activity_items([line.as_text, CakeView.image(line.look, C::CGSize[600, 600])], application_activities: nil)
        sheet.popover_presentation_controller&.source_item = button
        present_view_controller(sheet, animated: true, completion: nil)
      end

      def edit(_sender) = actions.edit(number)
    end

    # What else somebody can do with an order. A block holds the object that made it, and
    # the screen's button has these, so they are made here, with weak references to both.
    class OrderMenu
      def initialize(screen, button, actions, number)
        @screen = screen
        @button = button
        @actions = actions
        @number = number
      end

      def menu(order)
        Kit.menu("", [Kit.action(Named[:orders, :share], "square.and.arrow.up") { @screen.share(@button.__getobj__) }, *@actions.calendar(@number), *(changes(order.canceled) if order.may_change)])
      end

      private

      def changes(canceled)
        [
          *@actions.cake_answers(@number),
          Kit.action(Named[:orders, :add_to_showpieces], "photo.badge.plus") { @actions.show_off(@number) },
          *(Kit.action(Named[:orders, :forget_customer], "person.crop.circle.badge.xmark", destructive: true) { @actions.forget(@number) } if @actions.forgettable?(@number)),
          canceled ? Kit.action(Named[:orders, :reinstate_order], "arrow.uturn.backward") { @actions.reinstate(@number) } : Kit.action(Named[:orders, :cancel_order], "trash", destructive: true) { @actions.cancel(@number, @button.__getobj__) }
        ]
      end
    end
  end
end
