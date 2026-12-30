# frozen_string_literal: true

require_relative "../common/telling"

module Bakery
  # Somebody is about to put the pickup of an order into a calendar of theirs.
  class SeePickupEvent
    # `edit` has an `order`, as a LookUpOrder does, `orders` answers `sample?`, `clock` answers `now`, and `output` answers
    # _PickupEventOutput.
    def initialize(edit, orders:, clock:, output:)
      @edit = edit
      @orders = orders
      @clock = clock
      @output = output
    end

    # Tells `output` of the Pickup, or nil once none is to come, and whether there is none since the order is of the sample, of which
    # nothing leaves the app.
    def look
      order = @edit.order
      to_come = order.to_come?(@clock.now)
      sample = to_come && @orders.sample?(order.id.to_s)
      @output.pickup_event((Telling.pickup(order) if to_come && !sample), sample:)
    end
  end
end
