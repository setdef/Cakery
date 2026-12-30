# frozen_string_literal: true

module Bakery
  # A line of a bill: what it is for, and how many cents it adds or takes off.
  Charge = Data.define(:reason, :cents)

  # What an order costs, line by line.
  class Bill
    def initialize(order)
      @order = order
      @cake = order.cake
      @prices = order.prices
    end

    # Every line that isn't for nothing.
    def charges
      tiers = @cake.sizes.zip(tier_cents).map { |size, cents| Charge.new("#{size}-inch tier", cents || 0) }
      [*tiers, Charge.new("More flavors", flavor_cents), Charge.new("Piping", piping_cents), Charge.new("Rush", rush), Charge.new("Discount", -@order.discount)].reject { |charge| charge.cents.zero? }
    end

    # Never less than nothing, however large the discount. A search asks it of years of orders,
    # so it makes no lines.
    def total = [work + rush - @order.discount, 0].max

    private

    def work = (@prices.first_tier * @cake.tiers) + (@prices.more_each_tier * (0...@cake.tiers).sum) + flavor_cents + piping_cents
    # What each tier costs, from the top.
    def tier_cents = Array.new(@cake.tiers) { |index| @prices.first_tier + (@prices.more_each_tier * index) }
    def flavor_cents = @prices.another_flavor * (@cake.recipes.size - 1)
    def piping_cents = @prices.piping * @cake.piping * @cake.tiers

    # A part of the work, to the nearest cent.
    def rush = @order.rush ? (work * @prices.rush / 100r).round : 0
  end
end
