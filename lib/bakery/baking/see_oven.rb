# frozen_string_literal: true

require_relative "see_baking"

module Bakery
  # Somebody at the oven looks at what bakes, and at what waits for it.
  class SeeOven
    # `oven` is a RunOven, and `output` answers _OvenOutput.
    def initialize(oven, output)
      @oven = oven
      @output = output
    end

    def look
      baking = SeeBaking.told(@oven)
      waiting = @oven.waiting.map { |order| Telling.order(order) }
      @output.oven(Output::Oven.new(baking:, waiting:, there: [*baking.racks.map(&:order), *waiting].map(&:id)))
    end
  end
end
