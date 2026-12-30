# frozen_string_literal: true

require_relative "../bakery/order"
require_relative "of_a_kind"
require_relative "tally"

module Bakery
  # The repository of what customers paid, and got back. A payment is a thing by itself, so that two that are taken at once both count.
  class Payments
    include OfAKind

    def initialize(book, work)
      @book = book
      @work = work
    end

    # Those for an order that stand, by its id, in the order in which somebody took them, and what they come to, in cents.
    def of(order) = @received.of(order).filter_map { |id| @book.payment(id) }.sort_by { |payment| payment.at.to_i }
    def received(order) = @received[order]
    # The ids of the orders that some are for, also of payments that somebody took back.
    def orders(ids) = ids.map { |id| @book.paid_for(id) }

    def save(payment) = @work.save(kind, payment.id, payment)

    # Reads all of them, or only some anew, by their ids.
    def read_all = @received = Tally.new.tap { |tally| @book.each_payment { |id, order, cents| tally.count(id, order, cents) } }
    def read(ids) = ids.each { |id| @book.payment(id).then { |payment| @received.count(id, payment&.order, payment&.cents) } }

    private

    def kind = "payment"
  end
end
