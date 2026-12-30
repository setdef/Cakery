# frozen_string_literal: true

require_relative "keep_search"

module Bakery
  # Somebody looks at what the system's search finds of the bakery on this device.
  class SeeSearch
    # `search` is a KeepSearch, and `output` answers _SearchOutput.
    def initialize(search, output)
      @search = search
      @output = output
    end

    # An app that can't have anything found has none, whatever somebody chose.
    def look = @output.search(possible: @search.possible?, on: @search.possible? && @search.on?)
    # That the bakery that is open doesn't have a result that somebody chose. They can have `several`.
    def miss(several) = @output.not_here(several)
    # Goes on with what somebody did in the search, from the activity that the system handed the app. Tells `output` whether it was one of
    # the search's.
    def go_on(activity) = @output.went_on(@search.take_up(activity))
  end
end
