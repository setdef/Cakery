# frozen_string_literal: true

require_relative "output"
require_relative "../common/telling"
require_relative "../pantry"

module Bakery
  # What the use cases of the pantry tell of a shelf.
  module TellingShelves
    # Below this, a shelf that is low has next to nothing.
    NEXT_TO_NOTHING = Pantry::LOW / 3

    module_function

    # What an ingredient comes in, each an Output::Package.
    def packages(ingredient) = ingredient.packages.map { |package| Output::Package.new(package.several, package.holds) }

    # An Output::Shelf of an ingredient, by what is in the `pantry`.
    def shelf(pantry, one)
      Output::Shelf.new(id: one.id, name: one.name, unit: one.unit, place: one.place, on_shelf: pantry.on_shelf(one.id), left: pantry.left(one.id), level: pantry.level(one.id), low: pantry.low?(one.id), low_at: Pantry::LOW, nothing_at: NEXT_TO_NOTHING)
    end

    # All that somebody asks of it, an Output::ShelfTold, with those of the `orders` whose cakes will take some.
    def all(pantry, one, orders)
      takers = orders.select(&:to_bake?).filter_map { |order| order.cake.takes[one.id]&.then { |amount| Output::Taker.new(Telling.order(order), amount) } }
      Output::ShelfTold.new(shelf: shelf(pantry, one), room: one.room, packages: packages(one), contains: one.contains, takers:)
    end
  end
end
