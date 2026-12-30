# frozen_string_literal: true

module Bakery
  # What the bakery asks for its work, in cents, and `rush` in percent of the work. An
  # order keeps the prices of the day that it was taken.
  Prices = Data.define(:first_tier, :more_each_tier, :another_flavor, :piping, :rush)

  class Prices
    # `more_each_tier` is how much more a tier costs than the one above it.
    def initialize(first_tier: 60_00, more_each_tier: 30_00, another_flavor: 10_00, piping: 8_00, rush: 25) = super
  end
end
