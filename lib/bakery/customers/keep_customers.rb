# frozen_string_literal: true

module Bakery
  # Makes a customer of the sample one of the bakery's, once somebody entered an order for
  # them.
  # Nothing undoes this: the customer is on other devices by then, which never had the sample.
  class KeepCustomers
    # These are the repositories.
    def initialize(customers:, orders:)
      @customers = customers
      @orders = orders
    end

    def call
      sample = @customers.samples
      return if sample.empty?

      theirs = sample & @orders.entered_for
      @customers.keep("Keep Customer", theirs) if theirs.any?
    end
  end
end
