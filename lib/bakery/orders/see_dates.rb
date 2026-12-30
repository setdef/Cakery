# frozen_string_literal: true

require_relative "browse_dates"

module Bakery
  # Somebody looks at what there is at a place in the orders of years.
  class SeeDates
    # `dates` is a BrowseDates. `coming` says whether more of the bakery is on its way from another device, and `output` answers
    # _DatesOutput.
    def initialize(dates, coming:, output:)
      @dates = dates
      @coming = coming
      @output = output
    end

    # A `path` is as BrowseDates has it.
    def look(path = []) = @output.dates(Output::Dates.new(lines: @dates.lines(path), may_change: @dates.may_change?, coming: @coming.call))
  end
end
