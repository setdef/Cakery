# frozen_string_literal: true

# How a number is read that somebody typed.
require "minitest/autorun"
require_relative "../lib/main/core"

class TypedTest < Minitest::Test
  def read(text, unit = nil) = Bakery::Typed.number(text, unit)

  def test_a_number_as_people_write_it
    { "2" => 2, "1.5" => 1.5, "1,5" => 1.5, ".25" => 0.25, "2." => 2, " 1 1/2 " => 1.5, "3/4" => 0.75, "1½" => 1.5, "$40" => 40, "$1,500.50" => 1500.5, "1,500" => 1500, "2-1/2" => 2.5 }.each { |text, number| assert_equal number, read(text), text }
  end

  def test_what_is_no_number
    ["", "lots", "1.2.3", "-5", "1/0", "4 oz"].each { |text| assert_nil read(text), text }
  end

  def test_another_unit_for_the_same_thing
    assert_equal [0.5, 0.5, 3], [read("8 oz", "lb"), read("8oz", "lb"), read("3 lb", "lb")]
    assert_nil read("2 cups", "lb")
    assert_equal ["cup", ""], ["1 1/2 cup", "7"].map { |text| Bakery::Typed.unit(text) }
  end

  def test_a_form_remembers_a_text_that_is_no_number
    numbers = Bakery::Numbers.new

    assert_equal [2, 0.5, nil, nil], [numbers.read(:bags, "2"), numbers.read(:loose, "8 oz", "lb"), numbers.read(:room, " "), numbers.trouble]
    assert_nil numbers.read(:loose, "lots")
    assert_equal ["“lots” isn’t a number.", "lots", "2"], [numbers.trouble, numbers.shown(:loose, nil), numbers.shown(:bags, 2)]
    assert_equal [1, nil, nil], numbers.read_all(:lines, [["1", "lb"], ["", nil], ["2 cups", "lb"]])
    numbers.read(:loose, "")

    assert_equal "“2 cups” isn’t a number.", numbers.trouble
    numbers.read_all(:lines, [])

    assert_nil numbers.trouble
  end

  def test_a_number_in_a_field
    assert_equal ["", "85", "44.5", "0.333"], [nil, 85.0, 44.5, 1.0 / 3].map { |number| Bakery::Typed.write(number) }
  end
end
