# frozen_string_literal: true

require_relative "keep_pickups"
require_relative "output"

module Bakery
  # An owner looks at how it stands with all pickups in a calendar of theirs.
  class SeePickupCalendar
    # `pickups` is a KeepPickups, and `output` answers _PickupCalendarOutput.
    def initialize(pickups, output)
      @pickups = pickups
      @output = output
    end

    def look
      @output.pickup_calendar(Output::PickupCalendar.new(owner: @pickups.owner?, possible: @pickups.possible?, on: @pickups.on?, refused: @pickups.refused?, unasked: @pickups.unasked?, state: @pickups.state,
                                                         calendar: @pickups.calendar&.then { |one| told(one) }, calendars: @pickups.calendars.map { |one| told(one) }))
    end

    private

    def told(calendar) = Output::Calendar.new(calendar.id, calendar.title, calendar.account)
  end
end
