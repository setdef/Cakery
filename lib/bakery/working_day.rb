# frozen_string_literal: true

require_relative "day"

module Bakery
  # What the bakery has time for: how many `tiers` it can bake in a day, and how many `hours` before a pickup each part of the
  # work begins.
  WorkingDay = Data.define(:tiers, :hours)

  class WorkingDay
    TIERS = 12

    def initialize(tiers: TIERS, hours: Task::HOURS) = super

    def with_hours(kind, number) = with(hours: hours.merge(kind => number))
    # How many days before a pickup the work on it can begin.
    def days_ahead = (hours.values.max.to_f / 24).ceil
  end
end
