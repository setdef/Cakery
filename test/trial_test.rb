# frozen_string_literal: true

# Whoever tries the app leaves the bakery that is on the device alone.
require "minitest/autorun"
require_relative "../lib/main/trial"

class TrialTest < Minitest::Test
  def test_a_trial_has_names_of_its_own
    assert_equal %w[Bakery Bakery.Tuesday], ["", "Tuesday"].map { |trial| Bakery::Trial.new(trial).name("Bakery") }
    assert_equal ["", "Tuesday-"], ["", "Tuesday"].map { |trial| Bakery::Trial.new(trial).mark }
  end

  # It is part of a path, and of a name in iCloud.
  def test_a_name_that_leads_elsewhere_is_refused
    ["../Bakery", "a b", "a\nb", "."].each { |trial| assert_raises(ArgumentError) { Bakery::Trial.new(trial) } }
  end
end
