# frozen_string_literal: true

require_relative "output"
require_relative "../flavors"
require_relative "../size"

module Bakery
  # Somebody looks up what the bakery bakes, and how.
  class SeeRecipes
    # `flavors` is the repository of these, and `stop` a StopBaking. `permission` answers `may_change?`, `coming` says whether more of the
    # bakery is on its way from another device, and `output` answers `flavors` with an Output::Flavors.
    def initialize(flavors:, stop:, permission:, coming:, output:)
      @flavors = flavors
      @stop = stop
      @permission = permission
      @coming = coming
      @output = output
    end

    # `selected` is the id of one, of which there is more to see, or nil.
    def look(selected = nil)
      all = @flavors.all.sort_by { |flavor| flavor.name.downcase }.map { |one| Output::FlavorInList.new(one.id, one.name, one.allergens, one.unsaid, takes(one)) }
      one = selected && @flavors.find(selected)
      @output.flavors(Output::Flavors.new(all:, selected: one && recipe(one), droppable: !one.nil? && @stop.droppable?(one.id), may_change: @permission.may_change?, coming: @coming.call))
    end

    private

    def recipe(flavor) = Output::Recipe.new(name: flavor.name, inches: flavor.inches ? Size.new(flavor.inches).to_s : "", contains: flavor.allergens, unsaid: flavor.unsaid, takes: takes(flavor), steps: flavor.method)
    # What a tier takes, an Output::Takes for each ingredient.
    def takes(flavor) = flavor.takes.map { |id, amount| flavor.parts.fetch(id).then { |one| Output::Takes.new(one.name, amount, one.unit) } }
  end
end
