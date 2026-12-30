# frozen_string_literal: true

# How much of what arrives is taken in at a time.
require "minitest/autorun"
require_relative "../lib/storage/portions"

class PortionsTest < Minitest::Test
  def setup
    @now = 0.0
    @portions = Bakery::Portions.new(clock: -> { @now })
  end

  # Takes things in on a device that needs so many seconds for each, and some for each portion.
  # Returns how many were in each portion.
  def take(count, each:, portion: 0)
    sizes = []
    got = []
    @portions.each((1..count).to_a) do |things|
      @now += portion + (things.size * each)
      sizes << things.size
      got.concat(things)
    end

    assert_equal (1..count).to_a, got
    sizes
  end

  def test_everything_comes_once_and_in_its_order_whatever_the_device
    [0, 0.0001, 0.01, 1].each { |seconds| take(1000, each: seconds) }
    assert_empty take(0, each: 1)
  end

  def test_no_portion_takes_longer_than_a_moment_once_the_device_is_known
    slow = take(2000, each: 0.0008, portion: 0.01)

    assert_operator slow.drop(3).max * 0.0008 + 0.01, :<=, Bakery::Portions::MOMENT * 1.3
    assert_operator take(5000, each: 0.00005).max, :>, slow.max
  end

  def test_a_device_that_is_too_slow_for_a_moment_still_gets_on
    assert_equal [50, 10, 10], take(200, each: 0.001, portion: 5).first(3)
  end

  # What arrives day by day is one change or two, which says nothing of how many would fit.
  def test_a_few_that_were_quick_do_not_make_the_next_portion_larger
    20.times { take(1, each: 0.00001) }

    assert_equal 50, take(100, each: 0.0001).first
  end
end
