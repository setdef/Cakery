# frozen_string_literal: true

require_relative "output"
require_relative "../diary"

module Bakery
  # Somebody plans the baking of a day, and goes from day to day.
  class PlanDay
    attr_accessor :date

    # `orders` and `settings` are the repositories. `clock` answers `now` and `today`, `permission` answers `may_change?`, and `acts` has
    # each act count as one.
    def initialize(orders:, settings:, clock:, permission:, acts:)
      @orders = orders
      @settings = settings
      @clock = clock
      @permission = permission
      @acts = acts
      @date = clock.today
    end

    def may_change? = @permission.may_change?
    def day(date = self.date) = Diary.new(@orders.schedule, @settings.working_day).day(date)
    def today = @clock.today
    # When an order for the day is picked up, until somebody says otherwise: at noon, or today
    # at the next full hour once noon has gone by. Somebody can write down an order for a day
    # that has gone by, too.
    def pickup
      now = @clock.now
      Time.new(date.year, date.month, date.day, today? && now.hour >= 12 ? [now.hour + 1, 23].min : 12)
    end

    # Has an order picked up on a day, at the hour that it had.
    def move(id, date = self.date)
      order = @orders.find(id) or return
      time = order.pickup
      @acts.act("Change of Pickup") { @orders.save(order.with(pickup: Time.new(date.year, date.month, date.day, time.hour, time.min)), :pickup) }
    end

    def today? = date == today

    # The parts of the work on an order.
    def tasks = Task::KINDS.keys
    # When a part of the work on an order begins, an Output::Begins.
    def begins(order, kind)
      task = Task.for(order, kind, @settings.working_day.hours)
      Output::Begins.new(task.at, task.at.to_date != order.date, task.done?)
    end

    # How much there is to do on a day, an Output::DayTold.
    def told(date = self.date) = day(date).then { |day| Output::DayTold.new(day.date, day.tiers, day.room, day.full?, day.tight_at) }
  end
end
