# frozen_string_literal: true

require_relative "boundary"
require_relative "../not_kept"
require_relative "../common/telling_reasons"
require_relative "after_fetching"

module Bakery
  # A copy that is being made or brought back, which can take long. Call `go_on` again and again, with
  # time for somebody's acts between.
  class CopyUnderWay
    # In seconds, how long nobody notices that something takes.
    UNNOTICED = 0.1

    # Why there is nothing to show for it, an Output::Reason, or nil.
    attr_reader :trouble

    # The block begins the work, and gives what answers `go_on`, `done`, and `stop`. `fault` hears of an
    # error that nobody foresaw.
    def initialize(fault, &)
      @fault = fault
      @wrong_password = false
      attempt { @work = yield }
    end

    # Does a little of it. Returns whether there is more to do.
    def go_on = attempt { @work.go_on } || false

    # Does as much of it as nobody notices. Returns whether there is more to do.
    def begin
      ends = now + UNNOTICED
      more = go_on
      while more && now < ends
        # Another thread can be at work on it.
        sleep(0.002)
        more = go_on
      end
      more
    end

    # How much is done, from 0 to 1.
    def done = @work&.done || 0.0
    # Whether something of the copy has yet to come from iCloud, and as AfterFetching has it, how many
    # files are here.
    def fetching? = fetched_first&.fetching? || false
    def files = fetched_first&.files
    # Whether it takes another password, as far as anybody can tell.
    def wrong_password? = @wrong_password

    # Ends it, and leaves nothing of it.
    def stop = @work&.stop

    private

    def fetched_first
      case work = @work
      when AfterFetching then work
      end
    end

    def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)

    def attempt
      yield unless trouble
    rescue CannotOpen, NotKept, SystemCallError => e
      @wrong_password = e.is_a?(WrongPassword)
      @trouble = TellingReasons.of(e)
      nil
    rescue StandardError => e
      # The work is over with it, and would otherwise look as if it were done.
      @fault.call(e)
      @trouble = TellingReasons.of(e)
      nil
    end
  end
end
