# frozen_string_literal: true

module Bakery
  # Somebody is done with what they filled in, and it goes into the book.
  class WriteDown
    # `filled` answers `write_down` with the id of what it was, and `output` answers _WrittenOutput.
    def initialize(filled, output)
      @filled = filled
      @output = output
    end

    def write_down = @output.written(@filled.write_down)
  end
end
