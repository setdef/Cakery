# frozen_string_literal: true

require_relative "telling_orders"

module Bakery
  # Somebody looks up all that a customer at the counter can ask about an order.
  class SeeOrderPage
    # These are as SeeOrder has them, and `output` answers _OrderPageOutput.
    def initialize(edit, answers, output)
      @edit = edit
      @answers = answers
      @output = output
    end

    def look = @output.page(Output::OrderPage.new(now: TellingOrders.now(@edit, @answers), cautions: @edit.warnings, facts: TellingOrders.facts(@edit), bill: TellingOrders.bill(@edit)))
  end
end
