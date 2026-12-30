# frozen_string_literal: true

module Bakery
  module Controllers
    # All pickups in a calendar of the owner's.
    class PickupCalendar
      # `see` answers _LooksAgain, and `pickups` _KeepsPickups.
      def initialize(see, pickups)
        @see = see
        @pickups = pickups
      end

      def look = @see.look
      def allow = @pickups.ask
      # Asks for leave where nobody has been asked, and calls the block once there is a calendar to
      # choose. It is on once somebody has chosen one.
      def turn_on(&) = @pickups.offer(&)
      def turn_off = @pickups.turn_off
      def choose(id) = @pickups.choose(id)
      def make = @pickups.choose_new
      # Somebody comes back to the app, and can have allowed it meanwhile, or refused it.
      def come_back = @pickups.look
      # Calls the block whenever it can stand otherwise.
      def when_changed(&) = @pickups.when_told(&)
    end
  end
end
