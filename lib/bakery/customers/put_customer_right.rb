# frozen_string_literal: true

require_relative "output"
require_relative "../customer"

module Bakery
  # Somebody puts right what the bakery knows of a customer, on all of their orders at once. It counts once they are done.
  class PutCustomerRight
    # `customer` is the one to begin with. `customers` is the repository of these, `acts` has each act count as one,
    # and `output` answers _CustomerFormOutput.
    def initialize(customer, customers:, acts:, output:)
      @before = @customer = customer
      @customers = customers
      @acts = acts
      @output = output
    end

    # Tells `output` how it stands.
    def look = @output.form(Output::CustomerForm.new(name: @customer.name, phone: @customer.phone, allergies:, complete: complete?, changed: @customer != @before))

    def allergies = @customer.allergies
    # Notes some parts of what is known: `name`, `phone`, or `allergies`.
    def change(**parts) = @customer = @customer.with(**parts)

    # Whether they still have a name.
    def complete? = !@customer.name.strip.empty?
    def write_down = @acts.act("Change of Customer") { @customers.save(@customer.with(name: @customer.name.strip, phone: @customer.phone.strip)) }
  end
end
