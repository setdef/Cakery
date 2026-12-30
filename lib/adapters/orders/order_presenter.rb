# frozen_string_literal: true

require_relative "../../bakery/orders/output"
require_relative "../common/elsewhere_presenter"
require_relative "../common/troubles_presenter"
require_relative "../words"
require_relative "order_rows_presenter"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::Order, one that somebody has before them.
    class OrderPresenter
      # What moves an order on, short enough for a row of a list, by the whole of it.
      SHORT = { "Put in Oven" => "Bake", "Take out of Oven" => "Take Out", "Finish Decorating" => "Finish", "Hand Over" => "Hand Over" }.freeze

      def initialize(shown) = @shown = shown

      # An Output::OrderNow.
      def order(now)
        line = OrderRowsPresenter.new.row(now.order)
        @shown.id = now.order.id
        @shown.line = line
        @shown.customer = now.order.customer
        @shown.label = "Order #{now.label}"
        @shown.state = "#{line.stage}, #{line.pickup}"
        @shown.heading = heading(now, line)
        @shown.taken = now.taken
        @shown.may_change = now.may_change
        @shown.canceled = now.order.canceled
        @shown.cancel_act = now.order.canceled ? "Reinstate Order" : "Cancel Order"
        @shown.answers = ElsewherePresenter.new.answers(now.answers)
        next_act(now)
        money(now)
      end

      # Whether there was an amount to take or to give back.
      def settled(done)
        @shown.refusal = done ? nil : "Enter an amount of more than nothing."
      end

      private

      def next_act(now)
        act = now.act
        hindrance = TroublesPresenter.new.hindrance(now.hindrance)
        @shown.act = act
        @shown.short_act = act && SHORT.fetch(act)
        @shown.hindrance = hindrance
        @shown.next_step = hindrance || act.to_s
        @shown.goes_on = now.taken && !now.order.canceled && !act.nil?
      end

      def money(now)
        back = !now.owed.positive?
        owed = now.owed.abs
        @shown.payment = Words.payment(now)
        @shown.paid = now.order.paid
        @shown.payable = now.payable
        @shown.paid_act = now.order.paid ? "Mark as Not Paid" : "Mark as Paid"
        @shown.open = !owed.zero?
        @shown.gives_back = back
        @shown.settling = back ? "Give Back" : "Take Payment"
        @shown.owed = owed / 100.0
        @shown.owed_words = "#{Words.money(owed)} #{back ? 'is to give back' : 'is owed'}."
        @shown.refusal = nil
      end

      def heading(now, line)
        customer = now.order.customer
        return "#{customer}, #{line.stage}" if now.taken

        customer.empty? ? "New Order" : customer
      end
    end
  end
end
