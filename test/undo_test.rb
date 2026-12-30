# frozen_string_literal: true

# Undoing what somebody did, for each thing that they can do: everything is then as
# it was, and doing it again gives what there was before.
require "minitest/autorun"
require_relative "recipe_parts"
require_relative "pantry_parts"
require_relative "fake_history"
require_relative "written_down"
require_relative "on_record"
require_relative "bakery_parts"
require_relative "order_parts"
require_relative "../lib/main/core"

class UndoTest < Minitest::Test
  include WrittenDown

  def setup
    @clock = FakeClock.new(Time.new(2027, 3, 1, 9))
    @records = Bakery::Sample.records(Date.new(2027, 3, 1), clock: @clock)
    @history = FakeHistory.new
    @oven = OrderParts.oven(@records, history: @history)
    @answers = OrderParts.answers(@records, history: @history)
  end

  def wait(minutes)
    @clock.pass(minutes)
    @oven.look
  end

  def tobias = @edit ||= OrderParts::OneOrder.new(@records, @records.orders.all.find { |order| order.customer.name == "Tobias Marsh" }.number, history: @history)

  # All that a screen can show of the bakery, but for the time.
  def everything = [@records.orders.all, OnRecord.oven(@records), @records.shelves.pantry.ingredients, @records.shelves.pantry.ingredients.map { |one| @records.shelves.pantry.on_shelf(one.id) }, @records.orders.canceled, @records.customers.all, @records.flavors.all, @records.settings.prices, @records.settings.name, @records.settings.working_day]

  def assert_can_be_undone
    before = everything
    yield
    after = everything

    refute_equal before, after
    @history.undo

    assert_equal before, everything
    @history.undo

    assert_equal after, everything
    @history.undo

    assert_equal before, everything
  end

  def test_taking_an_order
    assert_can_be_undone { OrderParts.take(@records, history: @history).call(allergy_free: true) }
  end

  def test_changing_an_order
    assert_can_be_undone { tobias.change(paid: true, notes: "Call first") }
  end

  def test_canceling_an_order
    assert_can_be_undone { tobias.cancel }
  end

  def test_canceling_an_order_whose_cake_is_in_the_oven
    tobias.advance
    wait(20)
    assert_can_be_undone { tobias.cancel }
    wait(100)

    assert_equal Bakery::Stage::DECORATING, tobias.order.stage
  end

  def test_moving_an_order_through_each_stage
    4.times { assert_can_be_undone_and_do_it_again { tobias.advance } }

    assert_equal Bakery::Stage::HANDED_OVER, tobias.order.stage
  end

  def assert_can_be_undone_and_do_it_again(&act)
    assert_can_be_undone(&act)
    @history.undo
  end

  def test_taking_a_cake_out_puts_it_back_for_as_long_as_it_was_there
    tobias.advance
    wait(20)
    tobias.advance
    @history.undo

    assert_equal 20, @oven.baking.first.batch.minutes
  end

  def test_a_cake_that_is_done_is_out_or_needs_some_more_minutes
    tobias.advance
    wait(500)
    id = tobias.id
    assert_can_be_undone { @answers.answer(id, "5") }
    @answers.answer(id, "out")

    refute @records.orders.in_oven?(id)
    @history.undo

    assert @records.orders.in_oven?(id)
  end

  def test_undoing_a_cake_that_is_done_meanwhile
    tobias.advance
    wait(500)
    @history.undo

    assert_equal Bakery::Stage::ORDERED, tobias.order.stage
    assert_empty @oven.baking
  end

  def test_putting_the_next_cake_into_the_oven
    assert_can_be_undone { @oven.put_next_in }
  end

  def test_setting_the_oven
    assert_can_be_undone { @oven.set("Bake", 45) }
  end

  def test_filling_a_shelf
    assert_can_be_undone { PantryParts.stock(@records, history: @history).restock("Lemons", 5) }
  end

  def test_losing_and_counting
    pantry = PantryParts.stock(@records, history: @history)
    assert_can_be_undone { pantry.lose("Eggs", 6) }
    assert_can_be_undone { pantry.count("Flour", 12.5) }
  end

  def test_setting_the_bakery_up
    set_up = BakeryParts.set_up(@records, history: @history)
    assert_can_be_undone { set_up.rename("Crumb & Co.") }
    { first_tier: 65_50, tiers_a_day: 15, oven_room: 5, bake: 7 }.each { |name, number| assert_can_be_undone { set_up.set_number(name, number) } }
    assert_can_be_undone { write_flavor(@records, @history, "lemon", name: "Meyer Lemon") }
    assert_can_be_undone { write_flavor(@records, @history, name: "Pistachio", takes: { "sugar" => 1 }) }
    assert_can_be_undone { write_ingredient(@records, @history, "sugar", place: "Kitchen, Counter", contains: ["Kiwi"]) }
    assert_can_be_undone { RecipeParts.stop(@records, history: @history).drop("carrot") }
  end

  def test_an_order_goes_to_its_next_stage_through_the_oven_and_not_beside_it
    assert_raises(ArgumentError) { tobias.change(stage: Bakery::Stage::BAKING) }
  end
end
