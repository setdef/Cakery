# frozen_string_literal: true

require_relative "../allergens"

module Bakery
  # Finds out what somebody can be allergic to, by the names that this bakery has for it.
  class KnowAllergens
    # These are the repositories.
    def initialize(customers:, flavors:, ingredients:)
      @customers = customers
      @flavors = flavors
      @ingredients = ingredients
    end

    # A form asks again at each letter that somebody types, so it looks again only after a change.
    def all
      @all = nil unless @version == @customers.version
      @version = @customers.version
      @all ||= Allergens.in_order([*Allergens::MAJOR, *[*@flavors.all, *@ingredients.all].flat_map { |one| one.contains.to_a }, *@customers.all.flat_map(&:allergies)])
    end
  end
end
