# frozen_string_literal: true

module Bakery
  # Somebody changes how the bakery works: its name, its prices, and how much it can bake.
  class SetUpShop
    # `settings` is the repository of that, and `acts` has each act count as one.
    def initialize(settings:, acts:)
      @settings = settings
      @acts = acts
    end

    def name = @settings.name
    def rename(name)
      name = name.strip
      @acts.act("Change of Name") { @settings.rename(name) } unless name.empty?
    end

    # How far each number that staff set can go. They are wide, and only catch a slip.
    TWO_WEEKS = 0..(24 * 14)
    LIMITS = { tiers_a_day: 1..99, oven_room: 1..20, bake: TWO_WEEKS, decorate: TWO_WEEKS, rush: 0..200, first_tier: 0..1_000_000, more_each_tier: 0..1_000_000, another_flavor: 0..1_000_000, piping: 0..1_000_000 }.freeze
    # Which of them say how the bakery works, and which are amounts of money.
    WORK = %i[tiers_a_day oven_room bake decorate].freeze
    MONEY = %i[first_tier more_each_tier another_flavor piping].freeze
    # The part of the work that each number of hours is for.
    HOURS = { bake: "Bake", decorate: "Decorate" }.freeze

    def work = WORK
    def money = MONEY
    def limits(name) = LIMITS.fetch(name)
    # A number as it is. Amounts of money are in cents.
    def number(name)
      case name
      when :tiers_a_day then @settings.working_day.tiers
      when :oven_room then @settings.oven.room
      when *HOURS.keys then @settings.working_day.hours.fetch(HOURS.fetch(name))
      else @settings.prices.to_h.fetch(name)
      end
    end

    # An order that was taken keeps the prices of its day.
    def set_number(name, number)
      number = number.clamp(limits(name))
      @acts.act("Change of #{HOURS.key?(name) ? 'Hours' : name.to_s.tr('_', ' ').capitalize}") { save(name, number) }
    end

    private

    def save(name, number)
      case name
      when :tiers_a_day then @settings.save_working_day(@settings.working_day.with(tiers: number), :tiers)
      when :oven_room then @settings.save_oven(@settings.oven.with(room: number), :room)
      when *HOURS.keys then @settings.save_working_day(@settings.working_day.with_hours(HOURS.fetch(name), number), :hours)
      else @settings.save_prices(@settings.prices.with(name => number), name)
      end
    end
  end
end
