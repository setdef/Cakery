# frozen_string_literal: true

require_relative "../lib/main/core"

# Puts together what the tests need of the customers, as Main does it.
module CustomerParts
  def self.known(records) = Bakery::KnowCustomers.new(customers: records.customers, orders: records.orders)

  # Puts right some parts of what is known of a customer, by their id, as somebody does who writes down the form.
  def self.put_right(records, id, history:, **parts)
    form = Bakery::PutCustomerRight.new(records.customers.find(id), customers: records.customers, acts: records.acts(history), output: nil)
    form.change(**parts)
    form.write_down
  end
end
