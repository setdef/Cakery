# frozen_string_literal: true

module Bakery
  # Somebody at the counter or in the kitchen looks at what comes next today.
  class WorkToday
    # `orders` is the repository of these. `clock` answers `now` and `today`, and `permission` answers `may_change?`.
    def initialize(orders:, clock:, permission:)
      @orders = orders
      @clock = clock
      @permission = permission
    end

    def may_change? = @permission.may_change?
    def now = @clock.now
    # Whether nobody has ever ordered here.
    def unopened? = @orders.empty?

    # The orders that somebody has yet to pick up by the end of today, by their stage:
    # what waits at the counter first, and what has yet to bake last.
    def steps
      left = @orders.unfinished.select { |order| order.date <= @clock.today }
      left.group_by(&:stage).sort_by(&:first).reverse.to_h
    end
  end
end
