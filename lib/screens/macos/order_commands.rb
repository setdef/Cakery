# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # What somebody can do with the order that a window is about. AppKit gives a command to the
    # window's delegate when nothing nearer to the keyboard answers it, so each window's
    # delegate is one of these, and knows its order and the controller of that as `at_hand`, and its paper as `paper`.
    class OrderCommands < Step::NSObject
      adopt :NSWindowDelegate, :NSMenuItemValidation, :NSToolbarItemValidation

      FOR_AN_ORDER = %w[openOrder: advanceOrder: togglePaid: orderOneLikeThis: addToShowpieces: addToCalendar: cancelOrder: delete: showFonts: showOrderPage:].freeze
      # What somebody can say of a cake that is done, or needs more minutes, as an order has it.
      OF_A_CAKE = { "takeCakeOut:" => "out", "bakeFiveMore:" => "5", "bakeTenMore:" => "10" }.freeze
      FOR_A_PAPER = %w[printPaper: exportPaper: exportPdf: sharePaper:].freeze

      attr_reader :window

      def initialize(desk, office)
        super()
        @desk = desk
        @office = office
      end

      # The undo manager that the Edit menu asks, one for all windows, since they show one bakery.
      def window_will_return_undo_manager(_window) = @desk.history.manager

      # The order as it stands, or nil.
      def order = Looked.at(at_hand)

      def open_order(_sender) = order&.then { |order| @office.open_window(order.id) }
      def advance_order(_sender) = order&.then { |order| @office.advance(order.id) }
      def toggle_paid(_sender) = act { |controller, order| controller.mark_as_paid(!order.paid) }
      def take_cake_out(_sender) = say_of_cake("takeCakeOut:")
      def bake_five_more(_sender) = say_of_cake("bakeFiveMore:")
      def bake_ten_more(_sender) = say_of_cake("bakeTenMore:")
      def order_one_like_this(_sender) = order&.then { |order| @office.fill_in(like: order.id) }
      def add_to_showpieces(_sender) = order&.then { |order| @office.show_off(order.id) }
      def add_to_calendar(_sender) = pickup_event&.entry&.then { |entry| @office.add_to_calendar(entry) }
      # Nobody asks whether to, since Undo takes it back. A canceled order can be taken up again.
      def cancel_order(_sender) = act { |controller, order| order.canceled ? controller.reinstate : controller.cancel }
      def delete(sender) = cancel_order(sender)
      def show_fonts(sender) = form.show_fonts(sender)

      def show_order_page(sender) = form.show_page(sender.title)

      def print_paper(_sender) = paper&.print
      def export_paper(_sender) = paper&.export
      def export_pdf(_sender) = paper&.export_pdf
      def share_paper(_sender) = paper&.share
      def set_up_page(_sender) = Paper.set_up_page(window)

      def validate_menu_item(item)
        item.title = move_on if item.action == "advanceOrder:"
        item.title = order&.paid_act || Named[:orders, :mark_as_paid] if item.action == "togglePaid:"
        item.title = order&.cancel_act || Named[:orders, :cancel_order] if item.action == "cancelOrder:"
        item.tool_tip = pickup_event&.hindrance if item.action == "addToCalendar:"
        possible?(item.action)
      end

      def validate_toolbar_item(item)
        item.tool_tip = move_on if item.action == "advanceOrder:"
        possible?(item.action)
      end

      private

      # Gives the block the controller of the order, and the order as it stands.
      def act
        controller, order = at_hand
        return unless controller && order

        controller.look
        yield controller, order
      end

      def say_of_cake(action) = act { |controller, _order| controller.answer(OF_A_CAKE.fetch(action)) }
      def pickup_event = Looked.at(order&.then { |order| @desk.house.pickup_event(order.id) })
      # What the kitchen has of it, and that on paper.
      def ticket = Looked.at(order&.then { |order| @desk.house.ticket(order.id) })
      def ticket_paper = ticket&.then { |ticket| Paper.new(window, ticket.title, ticket.lines) }

      def possible?(action)
        return false unless @desk.allows?(action)
        return order&.then { |order| order.hindrance.nil? } || false if action == "advanceOrder:"
        return order&.answers&.key?(OF_A_CAKE.fetch(action)) || false if OF_A_CAKE.key?(action)
        return order&.payable || false if action == "togglePaid:"
        return !pickup_event&.entry.nil? if action == "addToCalendar:"
        # Command-Delete is for the text while somebody types.
        return false if %w[cancelOrder: delete:].include?(action) && window.first_responder.is_a?(Step::NSText)

        (!FOR_AN_ORDER.include?(action) || !order.nil?) && (!FOR_A_PAPER.include?(action) || !paper.nil?)
      end

      # What moving the order on means, or why it can't go on.
      def move_on = order&.next_step || Named[:orders, :move_on]
    end
  end
end
