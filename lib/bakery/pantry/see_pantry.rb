# frozen_string_literal: true

require_relative "telling_shelves"

module Bakery
  # Somebody looks at the shelves: what is on them, and what runs low.
  class SeePantry
    # `shelves` answers `pantry` with what is on them now, and `orders` and `flavors` are the repositories. `permission`
    # answers `may_change?`, `coming` says whether more of the bakery is on its way from another device, and `output` answers
    # _PantryOutput.
    def initialize(shelves:, orders:, flavors:, permission:, coming:, output:)
      @shelves = shelves
      @orders = orders
      @flavors = flavors
      @permission = permission
      @coming = coming
      @output = output
    end

    # Tells `output` of all of them, and more of the one that somebody `selected`, by its id, or nil.
    def look(selected = nil)
      pantry = @shelves.pantry
      one = pantry.ingredients.find { |ingredient| ingredient.id == selected }
      shelves = pantry.ingredients.map { |ingredient| TellingShelves.shelf(pantry, ingredient) }
      @output.pantry(Output::Pantry.new(shelves:, places: by_place(shelves), low: shelves.count(&:low), selected: one && TellingShelves.all(pantry, one, @orders.unfinished),
                                        droppable: !one.nil? && @flavors.all.none? { |flavor| flavor.takes.key?(one.id) }, may_change: @permission.may_change?, coming: @coming.call))
    end

    private

    # Those that run low come first, wherever they are.
    def by_place(shelves)
      low, others = shelves.partition(&:low)
      { nil => low, **others.group_by(&:place) }.reject { |_, some| some.empty? }
    end
  end
end
