# frozen_string_literal: true

require_relative "../typing/typed"

module Bakery
  module Controllers
    # The oven, with what bakes, what waits for it, and how the next cake bakes.
    class Oven
      # `see` answers _LooksAgain, `run` _RunsOven, and `set` _SetsOven.
      def initialize(see, run, set)
        @see = see
        @run = run
        @set = set
      end

      def look = @see.look
      # Puts the cake of an order in, by the order's id, or the first that waits.
      def put_in(id) = @run.put_in(id)
      def put_next_in = @run.put_next_in
      # Somebody typed an amount for a part of the baking, or turned its wheel, by the places of these.
      def type(place, text) = @set.set(place, Typed.number(text), text)
      def choose(place, offer) = @set.choose(place, offer)
    end

    # The day that somebody plans.
    class Plan
      # `see` answers _SeesPlan, and `plan` _PlansDay.
      def initialize(see, plan)
        @see = see
        @plan = plan
      end

      # `days` has the dates of the days that the screen shows beside it.
      def look(days = []) = @see.look(days)
      def choose(date)
        @plan.date = date
      end

      # Has an order picked up on a day, at the hour that it had. Without a `date`, that is the day that somebody chose.
      def move(id, date = @plan.date) = @plan.move(id, date)
    end

    # What there is to see and nothing to do: what comes next today, a plan to print, and the marks of a calendar.
    class Looking
      # `see` answers _LooksAgain.
      def initialize(see) = @see = see
      def look = @see.look
    end
  end
end
