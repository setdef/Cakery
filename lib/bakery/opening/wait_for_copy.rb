# frozen_string_literal: true

require_relative "copy_under_way"
require_relative "output"

module Bakery
  # Somebody waits for a copy that is being made or brought back, and sees how far it is.
  class WaitForCopy
    # `work` is a CopyUnderWay, `kind` as Output::Copy has it, and `output` answers _CopyOutput. With `locked`, there is a password to
    # work on first.
    def initialize(work, kind, output, locked: false)
      @work = work
      @kind = kind
      @output = output
      @locked = locked
      @more = true
    end

    def look = @output.copy(Output::Copy.new(kind: @kind, more: @more, done: @work.done, fetching: @work.fetching?, files: @work.files, locked: @locked, trouble: @work.trouble, wrong_password: @work.wrong_password?))

    # Does as much of it as nobody notices, so that a screen needn't come and go for a small copy, or a little of it. Each tells `output` how
    # far it is then.
    def begin
      @more = @work.begin
      look
    end

    def go_on
      @more = @work.go_on
      look
    end

    # Ends it, and leaves nothing of it.
    def stop = @work.stop
  end
end
