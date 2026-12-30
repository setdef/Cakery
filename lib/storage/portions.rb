# frozen_string_literal: true

module Bakery
  # Splits what arrives into portions that each take a moment, so that whoever is at work
  # gets their turn between two. How much fits into a moment depends on the device and on the
  # years of orders that it has, so each portion is as large as the one before says.
  class Portions
    # In seconds. A screen has to show the result of an act within a tenth of one, and the act
    # can come at the start of a portion.
    MOMENT = 0.04
    # Each portion has costs of its own, whatever is in it, such as the wait for the drive.
    LEAST = 10
    MOST = 400

    def initialize(clock: -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) })
      @clock = clock
      @size = 50
    end

    # Calls the block with each portion.
    def each(things)
      until things.empty?
        portion = things.first(@size)
        things = things.drop(portion.size)
        started = @clock.call
        yield portion
        adapt(portion.size, @clock.call - started)
      end
    end

    private

    # One that was quick says little about a larger one, so the size grows step by step.
    def adapt(size, seconds)
      fits = seconds.zero? ? MOST : (size * MOMENT / seconds).to_i
      @size = fits.clamp(LEAST, [@size * 2, MOST].min) if size == @size || fits < @size
    end
  end
end
