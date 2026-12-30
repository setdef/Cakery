# frozen_string_literal: true

# The pantry as each app shows it, with no screen, no file, and no Step.
require "minitest/autorun"
require_relative "fake_history"
require_relative "held_to_signatures"
require_relative "pantry_parts"
require_relative "bakery_parts"
require_relative "order_parts"

HeldToSignatures.watch(Bakery::Controllers)
HeldToSignatures.hold([Bakery::House])

class PantryTest < Minitest::Test
  def setup
    @clock = FakeClock.new(Time.new(2027, 3, 1, 9))
    @records = Bakery::Sample.records(Date.new(2027, 3, 1), clock: @clock)
    @history = FakeHistory.new
  end

  def house(presenters = Bakery::Presenters::Mac.new) = PantryParts.house(@records, history: @history, presenters:)
  def pantry(selected = nil) = Looking.at(house.pantry, selected)
  def on_a_phone = Looking.at(house(Bakery::Presenters::Phone.new).pantry)
  def shelf(name, pantry = self.pantry) = pantry.shelves.find { |shelf| shelf.name == name }
  # What fills in a shelf, and the form that shows.
  def entry(id, *way) = house.shelf_entry(id, *way).tap { |controller, _| controller.look }

  def test_a_mac_has_a_text_for_each_column
    assert_equal ["flour", "Storeroom, Bins", "45 lb", "27.75 lb", false], shelf("Flour").then { |one| [one.id, one.place, one.on_shelf, one.left, one.low] }
    assert_equal [true, "Lemons"], shelf("Lemons").then { |one| [one.low, one.name] }
  end

  def test_an_iphone_has_the_amounts_in_one_text
    assert_equal "45 lb\n27.75 lb after the orders", shelf("Flour", on_a_phone).amounts
    refute_respond_to shelf("Flour", on_a_phone), :on_shelf
  end

  def test_what_the_orders_lack_is_said_as_that
    lemons, = entry("lemons", :counted)
    lemons.type(1, "4")
    lemons.write_down

    assert_equal "6 short", shelf("Lemons").left
    assert_equal "4\n6 short after the orders", shelf("Lemons", on_a_phone).amounts
  end

  def test_what_runs_low_comes_first_and_the_others_by_where_they_are
    sections = on_a_phone.sections

    assert_equal "Running Low", sections.keys.first
    assert_includes sections.fetch("Running Low").map(&:name), "Lemons"
    assert_includes sections.fetch("Storeroom, Bins").map(&:name), "Flour"
    assert_equal [sections.fetch("Running Low").size, "#{sections.fetch('Running Low').size} running low"], Looking.at(house.low_shelves).to_a
  end

  def test_what_is_known_of_a_shelf
    about = pantry("lemons").card

    assert_equal ["Lemons", "Kitchen, Counter", "dozen of 12", "6 for Imogen Vale, Tue, Mar 2"], [about.title, about.note, about.facts["Comes in"], about.lists.fetch("Orders That Take It").first]
    assert_equal about, Looking.at(house.shelf, "lemons").about
    assert_nil pantry("gone").card
    assert_equal [nil, nil, [], nil], Looking.at(house.shelf, "gone").to_a
  end

  def test_the_orders_that_take_from_a_shelf_and_that_none_does
    lemons = Looking.at(house.shelf, "lemons")

    assert_equal [["Imogen Vale", "6"], nil], [lemons.takers.first.then { |line| [line.customer, line.amount] }, lemons.nothing]
    @records.orders.all.each { |order| OrderParts::OneOrder.new(@records, order.id, history: @history).cancel }

    assert_equal [[], "No Orders"], Looking.at(house.shelf, "lemons").then { |shelf| [shelf.takers, shelf.nothing.title] }
  end

  def test_a_delivery_is_filled_in_by_the_places_of_its_numbers
    entry, form = entry("flour")

    assert_equal [["Came In", "Counted", "Lost"], 0, ["Bags of 50 lb", "Loose, in lb"], [true, false], false], [form.ways, form.way, form.fields.map(&:title), form.fields.map(&:whole), form.begun]
    entry.type(0, "2")

    assert_equal ["On the shelf: 45 lb now, 145 lb after this", "Put on Shelf", true, true], [form.summary, form.done, form.begun, form.complete]
    entry.write_down

    assert_equal ["145 lb", 1], [shelf("Flour").on_shelf, @history.acts.size]
  end

  def test_nobody_writes_down_less_than_what_they_typed
    entry, form = entry("flour")
    entry.type(0, "2")
    entry.type(1, "a few")

    assert_equal ["“a few” isn’t a number.", false, true], [form.summary, form.complete, form.begun]
    entry.type(1, "8 oz")

    assert_equal ["On the shelf: 45 lb now, 145.5 lb after this", true], [form.summary, form.complete]
  end

  def test_nobody_loses_more_than_there_is
    entry, form = entry("lemons")
    entry.choose(2)
    entry.type(1, "40")

    assert_equal ["The shelf has only 15. Count it first.", false], [form.summary, form.complete]
  end

  def test_the_shelves_are_on_their_way_while_another_device_has_more
    empty = BakeryParts.empty
    coming, here = [true, false].map { |coming| PantryParts.pantry(empty, coming:) }

    assert_equal ["On Its Way from iCloud", "The Shelves Are Empty"], [coming, here].map { |pantry| pantry.nothing.title }
    assert_equal [[], %w[newIngredient:]], [coming.on, here.on]
    assert_nil pantry.nothing
    empty.staff.define_singleton_method(:may_change?) { false }

    assert_equal ["The Shelves Are Empty", "", []], PantryParts.pantry(empty, coming: false).nothing.then { |nothing| [nothing.title, nothing.text, nothing.acts] }
  end

  # What a menu or a button on a Mac dims.
  def test_what_somebody_can_do_goes_by_what_is_selected_and_by_what_they_may
    on = ->(id = nil) { %w[newIngredient: putAwayDelivery: dropIngredient: showTakers:] & pantry(id).on }

    assert_equal %w[newIngredient:], on.call
    assert_equal %w[newIngredient: putAwayDelivery: showTakers:], on.call("flour"), "a flavor takes flour, so it stays"
    @records.staff.define_singleton_method(:may_change?) { false }

    assert_equal [[], %w[showTakers:]], [on.call, on.call("flour")]
  end
end
