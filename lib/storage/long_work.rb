# frozen_string_literal: true

module Bakery
  # Work that takes long, done piece by piece on the thread of the screens, so that somebody goes on
  # with theirs between two pieces, sees how far it is, and can stop it. Call `go_on` again and again.
  class LongWork
    # In seconds, for what `go_on` does at once. An act has to show its result within a tenth of one.
    MOMENT = 0.02

    # Somebody ended it. Only the work itself hears this.
    class Stopped < StandardError; end

    # How the work says that somebody else may have a turn.
    class Turns
      # These are for what is between two places of all the work.
      def initialize(from = 0.0, to = 1.0)
        @from = from
        @to = to
      end

      # The Turns for a part of this work, between two places in it.
      def part(from, to) = Turns.new(place(from), place(to))
      # After a piece, with how much of this is done, from 0 to 1.
      def reached(done) = Fiber.yield(place(done))
      # Until another thread is done with something.
      def wait = Fiber.yield(nil)

      # Has another thread do what can wait for the drive. That goes on by itself when somebody stops
      # the work, so it may use nothing that the work closes.
      def elsewhere(&)
        thread = Thread.new(&)
        thread.report_on_exception = false
        wait until thread.join(0)
        thread.value
      end

      private

      def place(done) = @from + (done * (@to - @from))
    end

    # How much is done, from 0 to 1, and what came of it.
    attr_reader :done, :result

    # The block does the work with the Turns that it gets, and gives what comes of it. It begins at
    # once, and goes on until its first turn. An `ensure` in it runs also when somebody stops it.
    def initialize
      @done = 0.0
      @work = Fiber.new do
        @result = yield Turns.new
        1.0
      end
      go_on(0)
    end

    # Goes on for a moment. Returns whether there is more to do, and raises what the work raises.
    def go_on(moment = MOMENT)
      ends = now + moment
      while @work.alive?
        done = @work.resume
        @done = done.clamp(@done, 1.0) if done
        break if done.nil? || now >= ends
      end
      @work.alive?
    end

    # Ends it where it is, once it has cleaned up after itself.
    def stop
      @work.raise(Stopped) if @work.alive?
    rescue Stopped
      nil
    end

    private

    def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  end
end
