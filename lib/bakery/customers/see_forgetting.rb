# frozen_string_literal: true

require_relative "output"

module Bakery
  # Somebody is about to have the bakery forget a customer, by their id, or by that of an order of theirs.
  class SeeForgetting
    # `forget` is a ForgetCustomer, and `output` answers _ForgettingOutput.
    def initialize(forget, output)
      @forget = forget
      @output = output
    end

    def look(customer)
      @output.forgetting(Output::Forgetting.new(customer:, name: @forget.name(customer), possible: @forget.possible?(customer), pickup: @forget.waits_for(customer)))
    end

    # An order that somebody undid taking has no customer to forget.
    def look_at_order(order)
      customer = @forget.customer_of(order)
      customer ? look(customer) : @output.gone
    end
  end
end
