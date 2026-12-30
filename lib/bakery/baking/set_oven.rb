# frozen_string_literal: true

module Bakery
  # Somebody sets how the next cake bakes, a part at a time, by the place of that.
  class SetOven
    # `oven` is a RunOven, and `see` has somebody look at it again. `output` answers `refused` with a text that the oven can't bake by.
    def initialize(oven, see, output)
      @oven = oven
      @see = see
      @output = output
    end

    # Takes the amount that somebody `typed`, which is nil for a text that is no number. An empty text leaves the part out.
    def set(place, amount, typed)
      return @output.refused(typed) unless (amount || typed.strip.empty?) && @oven.set(kind(place), amount)

      @see.look
    end

    # Takes one of those that there are to choose from, by its place among them.
    def choose(place, offer)
      @oven.choose(kind(place), offer)
      @see.look
    end

    private

    def kind(place) = @oven.kinds.fetch(place)
  end
end
