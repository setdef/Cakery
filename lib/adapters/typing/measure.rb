# frozen_string_literal: true

module Bakery
  # Units that people write for the same thing: a recipe says 8 oz of what the pantry has
  # in lb.
  module Measure
    # Grams, and milliliters, in one of each.
    WEIGHTS = { "g" => 1, "kg" => 1000, "oz" => 28.349523125, "lb" => 453.59237 }.freeze
    VOLUMES = { "ml" => 1, "l" => 1000, "tsp" => 4.92892159375, "tbsp" => 14.78676478125, "fl oz" => 29.5735295625, "cup" => 236.5882365, "pt" => 473.176473, "qt" => 946.352946, "gal" => 3785.411784 }.freeze
    WORDS = {
      "gram" => "g", "kilogram" => "kg", "kilo" => "kg", "ounce" => "oz", "pound" => "lb", "milliliter" => "ml", "liter" => "l", "teaspoon" => "tsp", "tablespoon" => "tbsp", "fluid ounce" => "fl oz",
      "c" => "cup", "pint" => "pt", "quart" => "qt", "gallon" => "gal"
    }.freeze

    # How many of a unit are in one of another, or nil when neither says so, as with pounds
    # and cups.
    def self.factor(from, into)
      from, into = [from, into].map { |unit| plain(unit) }
      return 1 if from == into

      [WEIGHTS, VOLUMES].find { |units| units.key?(from) && units.key?(into) }&.then { |units| units.fetch(from) / units.fetch(into).to_f }
    end

    def self.plain(unit) = unit.downcase.delete(".").strip.then { |word| [word, word.delete_suffix("s")].find { |one| WEIGHTS.key?(one) || VOLUMES.key?(one) || WORDS.key?(one) } || word }.then { |word| WORDS.fetch(word, word) }
  end
end
