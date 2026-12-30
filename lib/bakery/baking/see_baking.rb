# frozen_string_literal: true

require_relative "output"
require_relative "../common/telling"

module Bakery
  # Somebody looks at what bakes, and at how the next cake bakes.
  class SeeBaking
    # `oven` is a RunOven, and `output` answers _BakingOutput.
    def initialize(oven, output)
      @oven = oven
      @output = output
    end

    def look = @output.baking(SeeBaking.told(@oven))

    # An Output::Baking of a RunOven.
    def self.told(oven)
      racks = oven.baking.map { |baking| batch(baking) }
      parts = oven.kinds.map { |kind| Output::OvenPart.new(kind, oven.amount(kind), oven.common(kind), oven.offers(kind)) }
      Output::Baking.new(now: oven.now, racks:, next_out: racks.min_by(&:left), takes: oven.takes, parts:)
    end

    def self.batch(baking) = baking.batch.then { |batch| Output::Batch.new(Telling.order(baking.order), batch.phase&.kind, batch.phase&.amount, batch.left, batch.progress) }
    private_class_method :batch
  end
end
