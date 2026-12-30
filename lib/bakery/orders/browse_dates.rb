# frozen_string_literal: true

require "date"
require_relative "output"

module Bakery
  # Somebody goes through the orders of years, from a year to a month, to a day, and to an
  # order. Where they are is a path: the year, the month, the day, and the order's id, as far
  # as they went.
  class BrowseDates
    # What each step is, and the order at the end.
    KINDS = %i[year month day].freeze
    DEPTH = KINDS.size + 1

    # `orders` is the repository of these, and `permission` answers `may_change?`.
    def initialize(orders:, permission:)
      @orders = orders
      @permission = permission
    end

    def may_change? = @permission.may_change?

    # What there is at a place, each an Output::DateStep or an Output::DateOrder, with what to add to the
    # path to get there. The latest year is first, and a year goes from its first day to its last.
    def lines(path = [])
      return orders(path).map { |order| Output::DateOrder.new(order.id, order.pickup, order.customer.name) } if path.size == DEPTH - 1

      dates = @orders.schedule.how_many.select { |date, _| steps_to(date).first(path.size) == path }
      lines = dates.group_by { |date, _| steps_to(date).fetch(path.size) }.map { |step, some| Output::DateStep.new(step, KINDS.fetch(path.size), some.fetch(0).first, some.sum(&:last)) }
      path.empty? ? lines.reverse : lines
    end

    # The order that a path leads to, or nil.
    def order(path) = ends?(path) ? orders(path).find { |order| order.id == path.last } : nil

    # Whether a path is all the way at an order.
    def ends?(path) = path.size == DEPTH

    # The path to an order.
    def path(order) = [*steps_to(order.pickup), order.id]

    private

    # The steps of a path to a day.
    def steps_to(date) = [date.year, date.month, date.day]
    # The orders of the day that a path leads to.
    def orders(path) = path.first(DEPTH - 1).then { |year, month, day| @orders.schedule.on(Date.new(year, month, day)) }
  end
end
