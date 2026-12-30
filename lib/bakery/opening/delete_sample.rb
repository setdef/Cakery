# frozen_string_literal: true

require_relative "../customers/keep_customers"

module Bakery
  # Somebody has looked around enough, and deletes the sample, with the cakes that it shows as ideas.
  class DeleteSample
    # The first five are the repositories, and `acts` has each act count as one.
    def initialize(orders:, payments:, customers:, deliveries:, showpieces:, acts:)
      @orders = orders
      @payments = payments
      @customers = customers
      @deliveries = deliveries
      @showpieces = showpieces
      @acts = acts
    end

    # Whether there is some of it.
    def any? = [@orders, @showpieces].any? { |repository| repository.samples.any? }

    # What somebody entered stays, and so do the customers that their orders are for. An order of the sample goes even when somebody
    # changed it.
    def call
      KeepCustomers.new(customers: @customers, orders: @orders).call
      @acts.act("Delete Sample") do
        @orders.samples.flat_map { |order| @payments.of(order) }.each { |payment| @payments.remove(payment.id) }
        [@orders, @customers, @deliveries, @showpieces].each { |repository| repository.samples.each { |id| repository.remove(id) } }
      end
    end
  end
end
