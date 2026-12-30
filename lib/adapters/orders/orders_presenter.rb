# frozen_string_literal: true

require_relative "../../bakery/baking/output"
require_relative "../../bakery/orders/output"
require_relative "../words"

module Bakery
  module Presenters
    # Presents who took an order and its money, and when the work on it begins.
    class OrdersPresenter
      # An Output::Worker, or nothing for nil.
      def taker(worker) = worker ? Words.person(worker) : ""

      # What an Output::Payment was.
      def payment(payment) = payment.taker ? "#{payment.cents.negative? ? 'Given back by' : 'Paid to'} #{Words.person(payment.taker)}" : "Paid"

      # An Output::Begins, with a mark once it is done.
      def begins(begins) = "#{begins.at.strftime('%a ') if begins.another_day}#{Words.time(begins.at)}#{' ✓' if begins.done}"

      # An Output::DayTold.
      def day(day) = "#{Words.tiers(day.tiers)} of #{day.room}#{', which is full' if day.full}"
    end
  end
end
