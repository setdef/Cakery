# frozen_string_literal: true

# What the pantry's use cases rely on of its repositories. The ones that keep a journal and the ones that the tests keep in
# memory answer alike.
require "minitest/autorun"
require_relative "fake_history"
require_relative "pantry_parts"
require_relative "bakery_parts"

module PantryRepositories
  FLOUR = Bakery::Ingredient.new(id: "flour", name: "Flour", unit: "lb", packages: [Bakery::Package.new("bag", "bags", 50)])

  def came(amount, **) = Bakery::Delivery.new(id: deliveries.next_id, ingredient: "flour", amount:, at: 1_800_000_000, **)
  def save(*things) = acts.act("Save") { things.each { |one| (one.is_a?(Bakery::Delivery) ? deliveries : ingredients).save(one) } }

  def test_what_was_saved_is_found_by_its_id
    save(FLOUR)

    assert_equal ["Flour", "lb", 50], ingredients.find("flour").then { |one| [one.name, one.unit, one.packages.first.holds] }
    assert_nil ingredients.find("rye")
  end

  def test_an_ingredient_that_is_saved_again_takes_the_place_of_the_first
    save(FLOUR)
    save(ingredients.find("flour").with(room: 80))

    assert_equal [["flour", "Flour", 80]], ingredients.all.map { |one| [one.id, one.name, one.room] }
  end

  def test_two_deliveries_both_count
    save(FLOUR)
    2.times { save(came(50)) }

    assert_equal 100, shelves.pantry.on_shelf("flour")
  end

  def test_what_is_of_the_sample_is_known
    save(FLOUR, came(48, sample: true))
    save(came(5))

    assert_equal [48, 53], [shelves.of_sample("flour"), shelves.pantry.on_shelf("flour")]
  end

  def test_a_count_stays_true_once_the_sample_is_gone
    save(FLOUR, came(48, sample: true))
    stock.count("flour", 30)

    assert_equal [30, 0], [shelves.pantry.on_shelf("flour"), shelves.of_sample("flour")]
  end
end

class PantryInMemoryTest < Minitest::Test
  include PantryRepositories

  def setup = @memory = PantryParts::Memory.new
  def ingredients = @memory.ingredients
  def deliveries = @memory.deliveries
  def acts = @memory
  def shelves = @memory
  def stock = @memory.stock
end

class PantryInTheBookTest < Minitest::Test
  include PantryRepositories

  attr_reader :shelves, :ingredients, :deliveries, :acts

  def setup
    @book = Bakery::Book.new
    @records = BakeryParts.empty(@book)
    @history = FakeHistory.new
    @acts = @records.acts(@history)
    @shelves = @records.shelves
    @ingredients = @records.ingredients
    @deliveries = @records.deliveries
  end

  def stock = PantryParts.stock(@records, history: @history)

  # Otherwise somebody who counts a shelf would settle what two devices don't agree on elsewhere.
  def test_only_what_changed_is_written
    save(FLOUR)
    stock.count("flour", 30)

    assert_equal({ %w[ingredient flour] => %w[correction] }, @book.changes.to_a.last.writes.transform_values(&:keys))
  end

  def test_an_act_is_one_change_and_can_be_undone_as_one
    save(FLOUR, came(48, sample: true))
    before = @book.changes.count
    stock.count("flour", 30)

    assert_equal [1, 1], [@book.changes.count - before, @history.acts.size - 1]
  end

  def test_an_act_that_fails_leaves_nothing
    assert_raises(RuntimeError) { @acts.act("Restock Flour") { ingredients.save(FLOUR) && raise("the baker was called away") } }

    assert_empty @book.changes.to_a
    assert_raises(ArgumentError) { ingredients.save(FLOUR) }
  end
end
