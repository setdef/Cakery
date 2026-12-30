# frozen_string_literal: true

require_relative "know_customers"
require_relative "../common/telling"

module Bakery
  # Somebody looks at one customer, and at all of their orders.
  class SeeCustomer
    # `known` is a KnowCustomers, and `output` answers _CustomerOutput.
    def initialize(known, output)
      @known = known
      @output = output
    end

    # Tells `output` of a customer, by their id, with the ids of their orders, the latest first, or that they are gone. Its block gives the
    # Output::Order at a place, once the row shows.
    def look(id)
      customer = @known.told(id) or return @output.gone
      orders = @known.orders(id)
      @output.customer(customer, orders.map(&:id), &Telling.at(orders))
    end
  end
end
