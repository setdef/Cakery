# frozen_string_literal: true

require "date"

module Bakery
  # The clock on the wall of the bakery.
  class Clock
    # The block of `time` gives the time.
    def initialize(time = -> { Time.now }) = @time = time

    def now = @time.call
    def today = now.to_date
  end
end
