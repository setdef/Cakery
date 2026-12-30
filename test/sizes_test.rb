# frozen_string_literal: true

# Cakes of any shape and size.
require "minitest/autorun"
require_relative "order_parts"
require_relative "fake_history"
require_relative "worded"
require_relative "written_down"
require_relative "bakery_parts"
require_relative "../lib/main/core"

class SizesTest < Minitest::Test
  include Worded

  include WrittenDown

  Size = Bakery::Size
  Cake = Bakery::Cake

  def setup
    @clock = FakeClock.new(Time.new(2027, 3, 1, 9))
    @book = Bakery::Book.new(clock: @clock)
    @records = BakeryParts.empty(@book, clock: @clock)
    BakeryParts.beginning(@records).call
    @order = OrderParts::OneOrder.new(@records, OrderParts.take(@records, history: FakeHistory.new).call(allergy_free: true), history: FakeHistory.new)
  end

  def cake = @order.order.cake

  def test_sizes_are_read_as_people_write_them
    { "6, 9" => [6, 9], "8 and 10 inches" => [8, 10], "9 x 13" => ["9 × 13"], "13x18 in, 9.5" => ["13 × 18", 9.5], '6", 8"' => [6, 8] }.each do |text, sizes|
      assert_equal sizes.map(&:to_s), Size.read(text).map(&:to_s), text
    end
    ["", "large", "0", "9 x", "9 x 13 x 2", "-6"].each { |text| assert_nil Size.read(text), text }
  end

  def test_a_cake_keeps_the_sizes_that_somebody_chose
    @order.change_cake(sizes: Size.read("8, 10"))

    assert_equal [2, "8, 10"], [cake.tiers, Size.write(cake.sizes)]
    @order.change_cake(tiers: 3)

    assert_equal "8, 10, 13", Size.write(cake.sizes)
    @order.change_cake(shape: "Hexagon")

    assert_equal ["Hexagon", "8, 10, 13"], [cake.shape, Size.write(cake.sizes)]
    assert_includes OrderParts.ticket(@order).lines.map(&:text), "Cake: 3 tiers, hexagon, 8, 10, 13 inches, Vanilla"
    assert_includes @records.orders.shapes, "Hexagon"
  end

  def test_a_sheet_has_the_size_of_one
    @order.change_cake(shape: "Sheet")

    assert_equal ["9 × 13", ["9 × 13-inch tier", "Piping"]], [Size.write(cake.sizes), @order.order.bill.charges.map(&:reason)]
    @order.change_cake(shape: "Square")

    assert_equal "6", Size.write(cake.sizes)
  end

  def test_a_recipe_for_one_size_makes_more_for_a_larger_one
    write_flavor(@records, FakeHistory.new, "vanilla", inches: 6)
    @order.change_cake(sizes: Size.read("6, 12"))

    assert_in_delta 1 + 4, cake.takes["flour"]
    @order.change_cake(sizes: Size.read("6"), shape: "Square")

    assert_in_delta 4 / Math::PI, cake.takes["flour"], 0.001
  end

  def test_two_devices_that_change_the_shape_and_the_sizes_apart_have_both
    phone = Bakery::Book.new(clock: @clock)
    phone.receive(@book.changes)
    elsewhere = OrderParts::OneOrder.new(BakeryParts.empty(phone, clock: @clock), @order.id, history: FakeHistory.new)
    elsewhere.change_cake(shape: "Square")
    @order.change_cake(sizes: Size.read("8, 10"))
    @records.receive(phone.changes)

    assert_equal ["Square", "8, 10"], [cake.shape, Size.write(cake.sizes)]
    elsewhere.change_cake(sizes: Size.read("9 x 13"))
    @records.receive(phone.changes)

    assert_equal 1, warnings_of(@order).grep(/also wrote “(8, 10|9 × 13) inches” as the size/).size
  end

  def test_another_size_is_another_cake_to_bake
    @order.advance
    @order.change_cake(message: "Hello")

    assert_equal Bakery::Stage::BAKING, @order.order.stage
    @order.change_cake(sizes: Size.read("8"))

    assert_equal Bakery::Stage::ORDERED, @order.order.stage
  end
end
