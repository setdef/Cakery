# frozen_string_literal: true

require_relative "order"

module Bakery
  # Something to do for an order, and when to begin.
  Task = Data.define(:order, :kind, :at)

  class Task
    # The stage that an order is at while somebody does each kind of task.
    KINDS = { "Bake" => Stage::BAKING, "Decorate" => Stage::DECORATING, "Hand over" => Stage::READY }.freeze
    # How many hours before the pickup each begins, until somebody says otherwise. An order is
    # handed over at its pickup.
    HOURS = { "Bake" => 5, "Decorate" => 2 }.freeze

    def self.for(order, kind, hours = HOURS) = new(order, kind, order.pickup + (-3600 * hours.fetch(kind, 0)))
    def self.all_for(order, hours = HOURS) = KINDS.keys.map { |kind| self.for(order, kind, hours) }

    def done? = order.stage > KINDS.fetch(kind)
  end

  # A day at the bakery: the orders to pick up then, and how many tiers there is
  # time to bake.
  class Day
    attr_reader :date, :orders, :room

    # `hours` has how long before a pickup each task begins, and `later` the orders of the days
    # after, whose work can begin on this one.
    def initialize(date, orders, room:, later: [], hours: Task::HOURS)
      @date = date
      @orders = orders.sort_by(&:clock)
      @room = room
      @later = later
      @hours = hours
    end

    def tiers = orders.sum { |order| order.cake.tiers }
    # Below nothing when more was promised than there is time for.
    def tiers_left = room - tiers
    def full? = tiers_left <= 0
    # From how many tiers on there is hardly any.
    def tight_at = room - 1

    # What there is to do, in the order to do it.
    def tasks = [*orders, *@later].flat_map { |order| Task.all_for(order, @hours) }.select { |task| task.at.to_date == date }.sort_by(&:at)
  end
end
