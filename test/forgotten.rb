# frozen_string_literal: true

# Has a bakery forget a customer whose cake is still to come, which the app refuses, for the tests of what becomes of
# whatever says something of them.
module Forgotten
  # `folder` is the Folder that keeps the bakery.
  def self.call(records, folder, customer)
    folder.forget("Forget Customer", [["customer", customer], *records.orders.of_customers([customer]).map { |order| ["order", order] }])
  end
end
