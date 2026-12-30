# frozen_string_literal: true

# Who can eat a cake, as far as anybody at the bakery has said.
require "minitest/autorun"
require_relative "fake_history"
require_relative "worded"
require_relative "written_down"
require_relative "on_record"
require_relative "bakery_parts"
require_relative "order_parts"
require_relative "../lib/main/core"

class AllergensTest < Minitest::Test
  include Worded

  include WrittenDown

  Allergens = Bakery::Allergens

  def setup
    @records = Bakery::Sample.records(Date.new(2027, 3, 1), clock: FakeClock.new(Time.new(2027, 3, 1, 9)))
    @history = FakeHistory.new
    @set_up = BakeryParts.set_up(@records, history: @history)
  end

  # An order for a cake of one flavor, by somebody with these allergies.
  def order_for(*allergies, flavor: "Vanilla")
    id = OrderParts.take(@records, history: @history).call(customer: Bakery::Customer.new(name: "Ansel Birch", allergies:))
    OrderParts::OneOrder.new(@records, id, history: @history).tap { |edit| edit.change_cake(flavors: [flavor]) }
  end

  def warnings(...) = warnings_of(order_for(...)).grep(/allergic/)

  def test_the_list_begins_with_the_nine_that_us_law_names
    assert_equal %w[Milk Eggs Fish Shellfish] + ["Tree Nuts", "Peanuts", "Wheat", "Soybeans", "Sesame"], OnRecord.allergens(@records)
  end

  def test_what_somebody_writes_is_on_the_list_from_then_on
    order_for("Kiwi")

    assert_equal "Kiwi", OnRecord.allergens(@records).last
    write_ingredient(@records, @history, "sugar", contains: ["Lupin"])

    assert_equal %w[Kiwi Lupin], OnRecord.allergens(@records).last(2)
  end

  def test_a_name_is_read_as_people_write_it
    assert_equal ["Milk", "Soybeans", "Peanuts", "Kiwi"], Allergens.read("dairy, soy and peanut allergy & KIWIS", ["Kiwi"])
    assert_equal ["Dragon fruit"], Allergens.read(" dragon fruit ,, ")
  end

  def test_no_spelling_hides_a_warning
    ["milk", "MILK ", "Dairy", "milk products", "lactose"].each { |word| assert_equal 1, warnings(word).size, word }
    %w[nuts Nut walnuts almond tree-nut].each { |word| assert_match(/and this cake contains tree nuts/, warnings(word, flavor: "Carrot").first, word) }
    assert_empty warnings("Peanuts", flavor: "Carrot")
  end

  def test_whoever_writes_nuts_can_mean_either_kind
    write_flavor(@records, @history, name: "Nut Loaf", contains: %w[Wheat Eggs Nuts])

    ["Tree Nuts", "Peanuts", "Nuts"].each { |word| assert_match(/allergic to #{word.downcase}/, warnings(word, flavor: "Nut Loaf").first) }
  end

  def test_an_ingredient_has_it_though_the_recipe_doesn_t_say_so
    milk = order_for("Milk", flavor: "Carrot")

    assert_empty warnings_of(milk).grep(/allergic/)
    write_flavor(@records, @history, "carrot", takes: { "flour" => 1, "butter" => 0.5 })

    assert_equal ["Ansel Birch is allergic to milk, which this cake contains."], warnings_of(milk).grep(/allergic/)
    @history.undo
    write_ingredient(@records, @history, "carrots", contains: ["Milk"])

    assert_equal 1, warnings_of(milk).grep(/allergic/).size
  end

  def test_nobody_is_told_that_a_cake_is_safe_when_nobody_knows
    cocoa_butter = write_ingredient(@records, @history, name: "Cocoa Butter")
    write_flavor(@records, @history, "vanilla", takes: { "flour" => 1, cocoa_butter => 0.5 })

    assert_equal ["Nobody has said what Cocoa Butter contains, which is in this cake. Find out first, since Ansel Birch is allergic to sesame."], warnings("Sesame")
    write_ingredient(@records, @history, cocoa_butter, contains: [])

    assert_empty warnings("Sesame")
    write_flavor(@records, @history, name: "Mystery")

    assert_match(/\ANobody has said what Mystery contains/, warnings("Fish", flavor: "Mystery").first)
  end

  def test_a_word_that_no_recipe_speaks_of_is_a_doubt
    assert_equal ["Nobody has said whether this cake contains kiwi. Find out first, since Ansel Birch is allergic to kiwi."], warnings("Kiwi")
    write_ingredient(@records, @history, "sugar", contains: ["kiwis"])

    assert_equal ["Ansel Birch is allergic to kiwi, and this cake contains kiwis."], warnings("Kiwi")
  end

  def test_an_order_that_is_over_warns_of_nothing
    order = order_for("Milk")
    4.times { order.advance(settled: true) }

    assert_empty warnings_of(order)
  end
end
