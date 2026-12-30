# frozen_string_literal: true

module Bakery
  # Work on a copy that has yet to come to this device, for a CopyUnderWay. How much is done counts from
  # when all of it is here, so that a bar goes once from its beginning to its end.
  class AfterFetching
    # `fetching` answers `go_on`, `stop`, and `files`. The block begins the work, and without one there
    # is none.
    def initialize(fetching, &work)
      @fetching = fetching
      @begin = work
    end

    def go_on
      work = @work
      return work.go_on if work
      return true if @fetching.go_on

      @work = @begin&.call
      !fetching?
    end

    # Whether something of the copy has yet to come. And how many files are here, and of how many, or nil
    # when nobody can say.
    def fetching? = @work ? false : true
    def files = @fetching.files
    def done = @work&.done || 0.0
    def stop = (@work || @fetching).stop
  end
end
