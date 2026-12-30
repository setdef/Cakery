# frozen_string_literal: true

module Bakery
  # What a controller hands to a use case: plain values, with nothing of a screen in them.
  module Input
    # A rule to look for orders by: that a `fact` of an order, such as "tiers", passes a `test`,
    # such as "at least", against a `value`, or how many of its `parts` have to hold, :all or :any.
    class OrderRule < Data.define(:fact, :test, :value, :parts, :holds)
    end
  end
end
