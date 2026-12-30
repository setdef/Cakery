# frozen_string_literal: true

require_relative "../bakery/pantry"

module Bakery
  # Finds out what is on the shelves, from what came in, and what the orders take.
  class Shelves
    # These are the repositories.
    def initialize(ingredients, deliveries, orders)
      @ingredients = ingredients
      @deliveries = deliveries
      @orders = orders
    end

    def pantry = @pantry ||= Pantry.new(@ingredients.all, used: @orders.taken.used, promised: @orders.taken.promised, stocked: @deliveries.stocked | @ingredients.counted)

    # How much of an ingredient, by its id, a shelf has from the sample alone: what came in there, less what baking used.
    def of_sample(ingredient) = (@deliveries.of_sample(ingredient) - @orders.used_by_sample(ingredient)).round(3)

    # Something changed that can be about them.
    def renew = @pantry = nil
  end
end
