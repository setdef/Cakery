# frozen_string_literal: true

require_relative "day"
require_relative "schedule"
require_relative "working_day"

module Bakery
  # The bakery's diary, with a Day for each date.
  class Diary
    # `schedule` is a Schedule, and `working_day` a WorkingDay.
    def initialize(schedule, working_day)
      @schedule = schedule
      @working_day = working_day
    end

    # The days that have orders.
    def days = @schedule.dates.map { |date| day(date) }

    def day(date)
      later = (1..@working_day.days_ahead).flat_map { |days| @schedule.on(date + days) }
      Day.new(date, @schedule.on(date), room: @working_day.tiers, later:, hours: @working_day.hours)
    end

    # The day of an order, as it is once the bakery has that order.
    def day_with(order) = Day.new(order.date, [*@schedule.on(order.date).reject { |one| one.id == order.id }, order], room: @working_day.tiers)

    # The first one from a date on that still has room.
    def first_with_room(date)
      day = day(date)
      day.full? ? first_with_room(date.next_day) : day
    end
  end
end
