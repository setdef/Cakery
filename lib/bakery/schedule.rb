# frozen_string_literal: true

require_relative "order"

module Bakery
  # The orders that stand, by their pickup, and by the day of that. An order that changes takes
  # its place among them, since to sort years of orders again for each change is slow.
  class Schedule
    def initialize(orders)
      @orders = orders.reject(&:canceled).sort_by(&:clock)
      # A Date for each day, and not for each of the orders of years.
      @by_date = @orders.group_by { |order| order.clock[0, 10] }.each_value.to_h { |orders| [orders.fetch(0).date, orders] }
    end

    def orders = @orders.dup
    def dates = @by_date.keys
    def on(date) = @by_date.fetch(date, NOTHING)
    # How many orders each date has, from the first date on.
    def how_many = dates.sort.to_h { |date| [date, on(date).size] }

    # Puts an order in the place of the one that it was. Either can be nil, or canceled, and
    # then isn't here.
    def exchange(before, after)
      before, after = [before, after].map { |order| order unless order&.canceled }
      return replace(before, after) if before && after && before.clock == after.clock

      take_out(before) if before
      put_in(after) if after
    end

    private

    NOTHING = [] #: Array[Order]
    NOTHING.freeze
    private_constant :NOTHING

    def replace(before, after) = [@orders, @by_date.fetch(before.date)].each { |orders| orders[place(orders, before)] = after }

    def take_out(order)
      day = @by_date.fetch(order.date)
      [@orders, day].each { |orders| orders.delete_at(place(orders, order)) }
      @by_date.delete(order.date) if day.empty?
    end

    def put_in(order)
      [@orders, @by_date[order.date] ||= Array.new(0)].each { |orders| orders.insert(orders.bsearch_index { |one| one.clock > order.clock } || orders.size, order) }
    end

    # Where an order is among others, some of which can have the same pickup.
    def place(orders, order)
      first = orders.bsearch_index { |one| one.clock >= order.clock } || orders.size
      (first...orders.size).find { |index| orders.fetch(index).id == order.id } || raise(KeyError, "order #{order.id} isn't where it was")
    end
  end
end
