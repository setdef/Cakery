# frozen_string_literal: true

module Bakery
  # What a calendar gets for the pickup of an order, by the order's id: a title, and when it
  # starts and ends on the bakery's clock.
  PickupEvent = Data.define(:order, :title, :starts, :ends)
end
