# frozen_string_literal: true

require_relative "../bakery/chosen_calendar"
require_relative "../bakery/oven"
require_relative "../bakery/prices"
require_relative "../bakery/working_day"

module Bakery
  # The repository of how the bakery works. The book has all of that as one thing, and two people who each change something of it both
  # count. So each of these writes only the parts that it is given, by their names.
  class Settings
    # Where the book has it.
    PLACE = %w[settings bakery].freeze

    def initialize(book, work)
      @book = book
      @work = work
    end

    # What its staff call the bakery, or nil until somebody gives it a name.
    def given_name = @book.setting(:name)
    def name = given_name || "Bakery"
    def prices = @book.prices
    def working_day = WorkingDay.new(**{ tiers: @book.setting(:tiers_a_day), hours: @book.setting(:hours)&.then { |hours| Task::HOURS.merge(hours) } }.compact)
    def oven = OvenSetting.new(**{ room: @book.setting(:oven_room), phases: @book.phases }.compact)

    def calendar
      chosen = @book.setting(:pickups_calendar)
      on = @book.setting(:pickups_on)
      chosen ? ChosenCalendar.new(on:, id: chosen.fetch("id"), replaced: chosen["replaced"].to_a, made: chosen["made"] || false) : ChosenCalendar.new(on:)
    end

    def rename(name) = save({ name: })
    def save_prices(prices, *parts) = save(prices.to_h.slice(*parts))
    def save_working_day(day, *parts) = save({ tiers: [:tiers_a_day, day.tiers], hours: [:hours, day.hours] }.slice(*parts).each_value.to_h)
    def save_oven(oven, *parts) = save({ room: [:oven_room, oven.room], phases: [:phases, oven.phases] }.slice(*parts).each_value.to_h)
    # Which one it is stands in one field, since its parts make sense only together.
    def save_calendar(chosen) = save({ pickups_on: chosen.on, pickups_calendar: { "id" => chosen.id, "replaced" => chosen.replaced, "made" => chosen.made } })
    def save_calendar_off = save({ pickups_on: false })

    # An id for another choice of a calendar, which no other device gives out.
    def next_id = @work.next_id

    private

    def save(parts) = PLACE.then { |kind, id| @work.save(kind, id, parts) }
  end
end
