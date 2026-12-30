# frozen_string_literal: true

require_relative "telling_shelves"

module Bakery
  # Somebody looks at one shelf, and at the orders that take from it.
  class SeeShelf
    # `shelves` answers `pantry` with what is on them now, and `orders` answers `unfinished`. `output` answers _ShelfOutput.
    def initialize(shelves:, orders:, output:)
      @shelves = shelves
      @orders = orders
      @output = output
    end

    # Tells `output` of the shelf of an ingredient, by its id, or that it is gone.
    def look(id)
      pantry = @shelves.pantry
      one = pantry.ingredients.find { |ingredient| ingredient.id == id }
      one ? @output.shelf(TellingShelves.all(pantry, one, @orders.unfinished)) : @output.gone
    end
  end
end
