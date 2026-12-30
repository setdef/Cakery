# frozen_string_literal: true

module Bakery
  module Controllers
    # What the system's search finds of the bakery on this device, and what somebody does with a result of it.
    class SystemSearch
      # `see` answers _SeesSearch, and `search` _KeepsSearch.
      def initialize(see, search)
        @see = see
        @search = search
      end

      def look = @see.look
      def on(wanted)
        @search.on = wanted
      end

      # Somebody chose a result, by its identifier, or goes on with their search in the app.
      def choose(identifier) = @search.choose(identifier)
      def look_for(words) = @search.look_for(words)
      # The same from the activity that the system handed the app for it.
      def go_on(activity) = @see.go_on(activity)
      # What somebody chose isn't in the bakery that is open. They can have `several`.
      def miss(several) = @see.miss(several)
      # Looks again, since the search can have refused something, and calls the block once it is done.
      def settle(&) = @search.settle(&)

      # Each calls the block: with what to show, "order", "customer", or "idea", and its id, where the bakery that is open doesn't have that, with
      # the path of a page of the help, also while no bakery is open, and with the words that somebody searched for.
      def when_chosen(&) = @search.when_chosen(&)
      def when_missing(&) = @search.when_missing(&)
      def when_help_chosen(&) = @search.when_help_chosen(&)
      def when_searched(&) = @search.when_searched(&)
    end
  end
end
