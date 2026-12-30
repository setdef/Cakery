# frozen_string_literal: true

require_relative "fill_in_cake"
require_relative "output"

module Bakery
  # Somebody looks at what they fill in of a cake.
  class SeeCakeForm
    # `fill` is a FillInCake, and `output` answers _CakeFormOutput.
    def initialize(fill, output)
      @fill = fill
      @output = output
    end

    def look = @output.cake(cake)

    # Each tells `output` a thing that somebody asks while they type: how the cake would look with a message, how some of its letters do,
    # and whether a text says the sizes of its tiers.
    def look_saying(message) = @output.saying(@fill.look_saying(message))
    def look_at_letters(from, size) = @output.letters(@fill.pieces(from, size))
    def check_sizes(text) = @output.sizes(@fill.sizes?(text))

    private

    def cake
      order = @fill.order
      # An order that was canceled is there to read, and so is all of a bakery to somebody who may only look at it.
      Output::CakeForm.new(editable: @fill.may_change? && !order.canceled, look: @fill.look, most_tiers: @fill.tiers.end, sizes: @fill.sizes, shapes: @fill.shapes, message: @fill.cake.message, piping: @fill.cake.piping, most_piping: @fill.piping.end, price: order.price)
    end
  end
end
