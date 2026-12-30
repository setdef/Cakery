# frozen_string_literal: true

require_relative "../lib/main/core"

# Puts together what the tests need of the flavors and the ingredients, as Main does it.
module RecipeParts
  # What an output is told of a trouble, for forms that show nothing.
  class Told
    attr_reader :last

    %i[recipe ingredient trouble written].each { |name| define_method(name) { |told| @last = told } }
  end

  def self.parts(records, history) = { flavors: records.flavors, ingredients: records.ingredients, acts: records.acts(history) }

  def self.recipe(records, id = nil, history:, output: Told.new) = Bakery::WriteRecipe.new(id, **parts(records, history), output:)
  def self.ingredient(records, id = nil, history:, output: Told.new) = Bakery::WriteIngredient.new(id, **parts(records, history), output:)
  def self.stop(records, history:) = Bakery::StopBaking.new(**parts(records, history).slice(:flavors, :acts))
end
