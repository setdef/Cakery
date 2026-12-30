# frozen_string_literal: true

require_relative "../../bakery/orders/output"
require_relative "../words"
require_relative "cautions_presenter"
require_relative "order_presenter"
require_relative "orders_presenter"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::OrderPage, all that somebody at the counter asks about an order.
    class OrderPagePresenter
      def initialize(shown)
        @shown = shown
        shown.now = ViewModels::Order.new
        @now = OrderPresenter.new(shown.now)
      end

      # An Output::OrderPage.
      def page(page)
        @now.order(page.now)
        @shown.warnings = page.cautions.map { |caution| CautionsPresenter.new.present(caution) }
        @shown.facts = facts(page.facts)
        @shown.taken_by = OrdersPresenter.new.taker(page.facts.taken_by)
        @shown.bill = bill(page.bill)
      end

      private

      def facts(facts)
        cake = facts.cake
        about = { "Size" => Words.size(cake), "Flavor" => Words.list(cake.flavors), "Message" => cake.message, "Font" => facts.font, "Contains" => Words.contents(cake.contains, cake.unsaid), "Notes" => facts.notes, "Order" => facts.label, "Taken by" => OrdersPresenter.new.taker(facts.taken_by) }
        { "Customer" => Words.filled({ "Phone" => facts.phone, "Allergies" => Words.allergies(facts.allergies, facts.asked) }), "Cake" => Words.filled(about) }
      end

      def bill(bill)
        charges = bill.charges.map { |charge| line(charge.reason, charge.cents, false) }
        paid = bill.payments.map { |payment| line(OrdersPresenter.new.payment(payment), -payment.cents, true) }
        left = line(bill.owed.positive? ? "Owed" : "To Give Back", bill.owed.abs, true) unless bill.owed.zero?
        [*charges, line(bill.canceled ? "Fee" : "Total", bill.price, true), *paid, left].compact
      end

      def line(reason, cents, sum) = ViewModels::BillLine.new(reason, Words.money(cents), sum)
    end
  end
end
