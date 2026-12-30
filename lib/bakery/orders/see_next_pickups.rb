# frozen_string_literal: true

require_relative "output"
require_relative "../common/telling"

module Bakery
  # Somebody looks at which orders customers come for next.
  class SeeNextPickups
    # `orders` is the repository of these, and `output` answers _NextPickupsOutput.
    def initialize(orders, output)
      @orders = orders
      @output = output
    end

    def look(most) = @output.next_pickups(@orders.unfinished.first(most).map { |order| Telling.order(order) })
  end
end
