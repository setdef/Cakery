# frozen_string_literal: true

module Bakery
  # Somebody is about to cancel an order, or to say another fee for one that is canceled.
  class SeeCancellation
    # `edit` has an `order`, as a LookUpOrder does, and `output` answers _CancellationOutput.
    def initialize(edit, output)
      @edit = edit
      @output = output
    end

    # Tells `output` what the customer owes for the work, in cents: the fee of a canceled order, and otherwise the usual one.
    def look
      order = @edit.order
      @output.cancellation(order.customer.name, order.canceled ? order.price : order.usual_fee, canceled: order.canceled)
    end
  end
end
