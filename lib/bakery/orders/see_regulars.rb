# frozen_string_literal: true

require_relative "output"

module Bakery
  # Somebody looks for a customer who ordered before, to fill in another order of theirs.
  class SeeRegulars
    # `fill` is a FillInOrder, and `output` answers _RegularsOutput.
    def initialize(fill, output)
      @fill = fill
      @output = output
    end

    def look = @output.regulars(@fill.regulars)
  end

  # The same as they type the name: those whose name has that.
  class SeeFitting
    # `output` answers _FittingOutput.
    def initialize(fill, output)
      @fill = fill
      @output = output
    end

    def look = @output.fitting(@fill.fitting.map { |known| Output::Regular.new(known.id, known.customer.name, known.customer.phone, known.orders) })
  end
end
