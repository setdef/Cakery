# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # What the order costs, and the money that somebody takes for it or gives back.
    class PaymentFields < Step::NSObject
      attr_reader :view

      def initialize(subject)
        super()
        @subject = subject
        @fields = [rush, discount, fee]
        rush, discount, @fee = @fields.map(&:control)
        @canceled = Build.form({ Named[:orders, :fee_for_the_work] => Build.row(Build.label("$"), @fee) })
        @amount = NumberField.numbered(width: 90, says: Named[:orders, :amount_in_dollars])
        @lines = Build.column(spacing: 4)
        @bill = Step::NSBox.new
        @bill.title = Named[:orders, :bill]
        @bill.content_view = Build.fill(Step::NSView.new, @lines, margin: 8)
        Build.width(@bill, 250)
        @pay = pay_button
        @view = Build.column(rush, Build.row(Build.label(Named[:orders, :discount_so_much]), discount), @bill, @canceled, Build.row(Build.label("$"), @amount, @pay), spacing: 14)
      end

      def show(form)
        @fields.each { |field| field.show(form) }
        page = form && @subject.page
        order = page&.now
        @fee.enabled = order&.may_change || false
        @canceled.hidden = !order&.canceled
        show_payment(order)
        @lines.arranged_subviews.to_a.each(&:remove_from_superview)
        @bill.hidden = order.nil?
        return unless page

        page.bill.each { |one| @lines.add_arranged_subview(line(one)) }
      end

      # The button does what is likely next, and its menu has both.
      def pay(_sender) = with_amount { |order| order.gives_back }
      def take_payment(_sender) = with_amount { |_order| false }
      def give_back(_sender) = with_amount { |_order| true }

      private

      # Settles the amount that is in the field. The block gets the order, and says whether that is to give back.
      def with_amount
        dollars = @amount.number || 0
        # The field then has what is owed after that.
        @amount.window&.make_first_responder(nil)
        controller, order = @subject.at_hand
        return unless controller && order

        controller.look
        controller.settle(dollars, yield(order))
        Step.ns_beep if order.refusal
      end

      # The amount is what is owed, until somebody types another.
      def show_payment(order)
        [@amount, @pay].each { |control| control.enabled = order&.may_change || false }
        return unless order

        @amount.number = (order.owed if order.open) unless @amount.current_editor
        @pay.title = order.settling
      end

      def line(one)
        font = one.sum ? Step::NSFont.bold_system_font_of_size(13) : Step::NSFont.system_font_of_size(13)
        labels = [one.reason, one.amount].map { |text| Build.label(text).tap { |label| label.font = font } }
        Build.width(Build.row(labels.first, Build.space, labels.last), 230)
      end

      def rush
        box = Step::NSButton.checkbox_with_title(Named[:orders, :rush_order], target: nil, action: nil)
        Field.new(@subject, box, show: lambda { |control, form|
                                   control.title = form.rush_in_words
                                   control.state = form.rush ? Step::NSControlStateValueOn : Step::NSControlStateValueOff
                                 },
                                 change: ->(control, controller) { controller.rush(control.state == Step::NSControlStateValueOn) })
      end

      def discount = dollars(Named[:orders, :discount], :discount.to_proc) { |controller, text| controller.discount(text) }
      # What a customer who canceled owes for the work.
      def fee = dollars(Named[:orders, :fee_for_the_work], :fee.to_proc) { |controller, text| controller.fee(text) }

      # A field for an amount of money in the order, which the block changes.
      def dollars(says, read)
        field = NumberField.numbered(width: 70, says:)
        Field.new(@subject, field, show: ->(control, form) { control.text = read.call(form) }, change: ->(control, controller) { yield controller, control.text })
      end

      def pay_button
        menu = Step::NSMenu.alloc.init_with_title(Named[:orders, :payment])
        choices = PaymentChoices.new(self)
        { Named[:orders, :take_payment] => :take_payment, Named[:orders, :give_back] => :give_back }.each { |title, action| menu.add_item_with_title(title, action:, key_equivalent: "").target = choices }
        Step::NSComboButton.combo_button_with_title(Named[:orders, :take_payment], menu:, target: self, action: :pay)
      end
    end

    # The target of what the menu of that button has. Nothing leads from a menu to the window that it is
    # in, so with the fields as the target, the window would stay once somebody has closed it.
    class PaymentChoices < Step::NSObject
      def initialize(fields)
        super()
        @fields = Step::WeakRef.new(fields)
      end

      def take_payment(sender) = @fields.take_payment(sender)
      def give_back(sender) = @fields.give_back(sender)
    end
  end
end
