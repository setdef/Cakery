# frozen_string_literal: true

require_relative "allergens"
require_relative "pantry"

module Bakery
  # What the bakery knows how to bake, and what each tier of a cake takes of each
  # ingredient, by the id of that, in its unit.
  #
  # `parts` has those ingredients, by their ids. `contains` is what somebody wrote down that
  # people can be allergic to in it, beside what is in the ingredients. `inches` is how wide
  # the round tier is that the amounts are for, or nil when every tier takes the same. `more` is what a
  # later version of the app says of it in one cake, which this one passes on.
  Flavor = Data.define(:id, :name, :contains, :takes, :method, :parts, :inches, :more)

  class Flavor
    def initialize(id:, name: "", contains: [], takes: {}, method: [], parts: {}, inches: nil, more: []) = super

    # All that somebody can be allergic to in it, as far as anybody said.
    def allergens = Allergens.in_order([*contains, *ingredients.flat_map { |one| one.contains.to_a }])

    # What a tier of a size takes, by the ids of the ingredients.
    def takes_for(size, round:) = inches ? takes.transform_values { |amount| (amount * size.share(inches, round:)).round(3) } : takes

    # Whether somebody said of each ingredient what is in it. A flavor of nothing is one that
    # nobody has written down yet.
    def known? = takes.any? ? ingredients.all?(&:contains) : contains.any?
    # What nobody has said that of, by name.
    def unsaid = known? ? [] : ingredients.reject(&:contains).map(&:name)

    private

    def ingredients = takes.keys.map { |id| parts.fetch(id) { Ingredient.new(id:, name: Ingredient::UNKNOWN) } }
  end

  # The flavors that a bakery begins with, by name. Its staff change them.
  FLAVORS = [
    Flavor.new(id: "vanilla", name: "Vanilla", takes: { "flour" => 1.0, "sugar" => 0.75, "butter" => 0.5, "eggs" => 4 },
               method: ["Cream the butter and the sugar", "Beat in the eggs", "Fold in the flour"]),
    Flavor.new(id: "chocolate", name: "Chocolate", takes: { "flour" => 0.75, "sugar" => 1.0, "butter" => 0.5, "eggs" => 4, "cocoa" => 0.25 },
               method: ["Bloom the cocoa in hot water", "Cream the butter and the sugar", "Beat in the eggs", "Fold in the flour"]),
    Flavor.new(id: "lemon", name: "Lemon", takes: { "flour" => 1.0, "sugar" => 1.0, "butter" => 0.5, "eggs" => 3, "lemons" => 2 },
               method: ["Zest the lemons", "Cream the butter, the sugar, and the zest", "Beat in the eggs", "Fold in the flour and the juice"]),
    Flavor.new(id: "carrot", name: "Carrot", takes: { "flour" => 1.0, "sugar" => 0.75, "eggs" => 4, "carrots" => 1.0, "walnuts" => 0.25 },
               method: ["Grate the carrots", "Whisk the eggs and the sugar", "Fold in the flour, the carrots, and the walnuts"]),
    Flavor.new(id: "almond", name: "Almond", takes: { "almond-flour" => 1.0, "sugar" => 0.75, "butter" => 0.25, "eggs" => 5 },
               method: ["Whisk the eggs and the sugar", "Fold in the almond flour", "Pour in the melted butter"])
  ].to_h { |flavor| [flavor.name, flavor.with(parts: Ingredient::FIRST.select { |one| flavor.takes.key?(one.id) }.to_h { |one| [one.id, one] })] }.freeze
end
