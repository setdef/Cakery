# frozen_string_literal: true

require_relative "recipe_parts"
require_relative "../lib/main/core"

# Writes down flavors and ingredients as the app's forms do, for tests that need one of their own.
module WrittenDown
  # A new flavor, or changes to the one of an id. `takes` has how much a tier takes, by the ids of
  # the ingredients. Returns the flavor's id.
  def write_flavor(records, history, id = nil, takes: nil, **parts)
    recipe = RecipeParts.recipe(records, id, history:)
    recipe.lines = takes.map { |one, amount| Bakery::Input::Taken.new(name: records.shelves.pantry[one].name, amount:) } if takes
    fill_in(recipe, parts)
  end

  # The same for an ingredient. With no `contains`, nobody has said what is in it.
  def write_ingredient(records, history, id = nil, **parts)
    ingredient = RecipeParts.ingredient(records, id, history:)
    ingredient.harmless = parts[:contains] == []
    fill_in(ingredient, parts)
  end

  private

  def fill_in(form, parts)
    parts.each { |part, value| form.public_send("#{part}=", value) }
    form.write_down
  end
end
