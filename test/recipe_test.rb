# frozen_string_literal: true

# Somebody writes down a recipe, with what the pantry has and what it lacks.
require "minitest/autorun"
require_relative "recipe_parts"
require_relative "fake_history"
require_relative "worded"
require_relative "written_down"
require_relative "on_record"
require_relative "../lib/main/core"

class RecipeTest < Minitest::Test
  include Worded

  include WrittenDown

  Line = Bakery::Input::Taken

  def setup
    @records = Bakery::Sample.records(Date.new(2027, 3, 1), clock: FakeClock.new(Time.new(2027, 3, 1, 9)))
    @history = FakeHistory.new
  end

  def write(id = nil) = RecipeParts.recipe(@records, id, history: @history)

  def test_what_the_pantry_lacks_goes_there_with_the_recipe_as_one_act
    recipe = write
    recipe.name = "White Chocolate"
    recipe.lines = [Line.new(name: "flour", amount: 1), Line.new(name: "Cocoa Butter", amount: 0.25, unit: "lb"), Line.new]

    assert_equal [["Cocoa Butter"], ["Wheat"], ["Cocoa Butter"], nil], [recipe.unknown, recipe.brought, recipe.unsaid, trouble_of(recipe)]
    recipe.write_down

    assert_equal ["1 lb Flour", "0.25 lb Cocoa Butter"], OnRecord.flavor(@records, "White Chocolate").then { |flavor| flavor.takes.map { |id, amount| "#{Bakery::Words.amount(amount, flavor.parts[id].unit)} #{flavor.parts[id].name}" } }
    assert_equal 1, @history.acts.size
    @history.undo

    refute_includes @records.shelves.pantry.ingredients.map(&:name), "Cocoa Butter"
    refute_includes @records.flavors.all.map(&:name), "White Chocolate"
  end

  def test_a_recipe_has_only_what_it_takes
    60.times { |index| write_ingredient(@records, @history, name: "Spice #{index}") }

    assert_equal ["Flour", "Sugar", "Butter", "Eggs", "Lemons"], write("lemon").lines.map(&:name)
  end

  def test_what_is_wrong_is_said
    recipe = write

    assert_equal "It needs a name.", trouble_of(recipe)
    recipe.name = "lemon"

    assert_equal "There is a flavor called lemon already.", trouble_of(recipe)
    recipe.name = "Plum"
    recipe.lines = [Line.new(name: "Plums")]

    assert_equal "Say how much Plums a tier takes.", trouble_of(recipe)
    recipe.lines = [Line.new(amount: 2)]

    assert_equal "Say which ingredient that is.", trouble_of(recipe)
  end

  def test_an_ingredient_on_two_lines_is_taken_twice
    recipe = write("lemon")
    recipe.lines += [Line.new(name: "BUTTER", amount: 0.25), Line.new(name: "Glaze", amount: 1, unit: "cup"), Line.new(name: "glaze", amount: 2)]
    recipe.write_down

    assert_equal [0.75, 3], OnRecord.flavor(@records, "Lemon").takes.values_at("butter", @records.shelves.pantry["Glaze"].id)
    assert_equal "cup", @records.shelves.pantry["Glaze"].unit
  end

  def test_units_for_the_same_thing
    factors = [%w[oz lb], %w[Ounces lb.], %w[g kg], %w[tbsp cups], ["lb", ""], %w[cup lb], %w[dozen dozen]].map { |from, into| Bakery::Measure.factor(from, into)&.round(4) }

    assert_equal [0.0625, 0.0625, 0.001, 0.0625, nil, nil, 1], factors
  end
end
