# frozen_string_literal: true

require_relative "output"

module Bakery
  # Somebody moves an order on to its next stage. What has to be asked comes first: what the customer is allergic to, before the cake is
  # baked or goes out of the door, and then their money, as it is handed over. Whoever leaves a question open has changed nothing.
  class MoveOrderOn
    # `edit` has an `order`, as a LookUpOrder does, `advance` is an AdvanceOrder, and `output` answers _MoveOrderOnOutput.
    def initialize(edit, advance, output)
      @edit = edit
      @advance = advance
      @output = output
      @settled = false
      @paid = nil #: bool?
    end

    def advance
      @settled = false
      @paid = nil
      go_on
    end

    # What somebody said to the question: that the allergies are :settled, or that the customer has :paid what is left, or hasn't, :unpaid.
    def answer(said)
      said == :settled ? @settled = true : @paid = said == :paid
      go_on
    end

    private

    def go_on
      order = @edit.order
      name = order.customer.name
      cautions = @advance.to_settle(order)
      return @output.settle(name, cautions) if cautions.any? && !@settled
      return @output.collect(name, order.owed) if @paid.nil? && order.leaves_unpaid?

      @advance.call(order, settled: @settled, paid: @paid == true)
      @output.moved_on
    end
  end
end
