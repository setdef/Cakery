# frozen_string_literal: true

require_relative "../delivery"
require_relative "../pantry"

module Bakery
  # Somebody fills the shelves. A shelf is known by the id or the name of its ingredient.
  class StockPantry
    # `shelves` answers `pantry` with what is on them now, and `of_sample` with how much of an ingredient is of the sample alone. `ingredients` and `deliveries` are the repositories of these, `acts`
    # has each act count as one, and `clock` answers `now`.
    def initialize(shelves:, ingredients:, deliveries:, acts:, clock:)
      @shelves = shelves
      @ingredients = ingredients
      @deliveries = deliveries
      @acts = acts
      @clock = clock
    end

    def ingredient(key) = @shelves.pantry[key]

    # Puts what came in on its shelf, as a delivery note has it: a number of one of the
    # ingredient's packages, or of its unit. Two deliveries that come in at once are two.
    def restock(key, number, package = nil) = take_in(key, { package => number })
    # Puts several packages there as one act, by the number of each, and with nil what is
    # loose.
    def take_in(key, numbers) = deliver("Restock #{ingredient(key).name}", key, numbers)

    # How much the shelf will have after that, to show before somebody puts it there.
    def after(key, number, package = nil) = (@shelves.pantry.on_shelf(key) + ingredient(key).amount_of(number, package)).round(3)

    # Takes off what was spilled, broken, or spoiled.
    def lose(key, number, package = nil) = take_off(key, { package => number })
    def take_off(key, numbers) = deliver("Loss of #{ingredient(key).name}", key, numbers.transform_values(&:-@))

    # Somebody counted the shelf, and found another amount than the book has: `loose` in the ingredient's unit, and a number
    # of each of its packages. A delivery of the sample's evens out what the shelf has from the sample.
    def count(key, loose, packages = {})
      ingredient = ingredient(key)
      found = loose + packages.sum { |package, number| ingredient.amount_of(number, package) }
      sample = @shelves.of_sample(ingredient.id)
      @acts.act("Count of #{ingredient.name}") do
        @ingredients.save_count(ingredient.counted(found, on_shelf: @shelves.pantry.on_shelf(key), sample:))
        @deliveries.save(delivery(ingredient, -sample, sample: true)) unless sample.zero?
      end
    end

    private

    def deliver(act, key, numbers)
      ingredient = ingredient(key)
      @acts.act(act) do
        numbers.reject { |_, number| number.zero? }.each { |package, number| @deliveries.save(delivery(ingredient, ingredient.amount_of(number, package), packages: package && [number, package.one, package.holds])) }
      end
    end

    def delivery(ingredient, amount, **more) = Delivery.new(id: @deliveries.next_id, ingredient: ingredient.id, amount:, at: @clock.now.to_i, **more)
  end
end
