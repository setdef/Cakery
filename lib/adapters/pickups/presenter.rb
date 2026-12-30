# frozen_string_literal: true

require_relative "../../bakery/pickups/output"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::PickupCalendar, all pickups in a calendar of the owner's.
    class PickupCalendarPresenter
      # Why this device keeps none there, by how it stands.
      WHY_NOT = {
        unasked: "All pickups are in a calendar. This device takes part once Cakery may see your calendars.",
        refused: "Cakery may not see your calendars on this device. Allow it in the settings of the device, under Privacy & Security > Calendars.",
        elsewhere: "The calendar was chosen on another device, and this one doesn’t see its pickups there yet. Wait for them, or choose the calendar here.",
        gone: "The calendar that you chose isn’t there. Choose another one."
      }.freeze
      ABOUT = "Each pickup that is still to come is there once, told as a notification tells a cake, and at its time on the bakery’s clock. Cakery puts the time and the title right, and leaves what you add."

      def initialize(shown)
        @shown = shown
        shown.title = "All Pickups in a Calendar"
        shown.of_calendar = "Calendar"
        shown.of_new = "Make a Calendar for Cakery"
        shown.about = ABOUT
      end

      # An Output::PickupCalendar.
      def pickup_calendar(now)
        @shown.shown = now.owner
        @shown.possible = now.possible
        @shown.on = now.on
        @shown.why_not = why_not(now)
        @shown.way_on = way_on(now)
        @shown.chosen = now.calendar&.id
        @shown.calendar = now.calendar ? label(now.calendar) : "None"
        @shown.choices = now.calendars.map { |one| [one.id, label(one)] }
      end

      private

      def why_not(now)
        return "This copy of Cakery can’t use your calendars. Ask whoever set it up for one that can. You can still add a pickup by itself, with Add to Calendar in the menu of its order." unless now.possible

        # Whoever has said no reads where to change their mind, though nothing is on.
        WHY_NOT[now.refused ? :refused : now.state]
      end

      def way_on(now)
        return unless now.possible
        return :ask if now.on && now.unasked

        :settings if now.refused
      end

      def label(calendar) = "#{calendar.title} (#{calendar.account})"
    end
  end
end
