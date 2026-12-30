# frozen_string_literal: true

require_relative "../common/controller"

module Bakery
  module Controllers
    # Who has ordered here.
    class Customers
      # `see` answers _SeesCustomers.
      def initialize(see) = @see = see
      # `typed` is what somebody looks for, and `selected` the id of the one whom they selected, or nil.
      def look(typed = "", selected = nil) = @see.look(typed, selected)
    end

    # One customer, by their id.
    class Customer
      # `see` answers _SeesCustomer.
      def initialize(see) = @see = see
      def look(id) = @see.look(id)
    end

    # The bakery forgets a customer, who asked for that.
    class Forgetting
      # `see` answers _SeesForgetting, and `forget` _ForgetsCustomer.
      def initialize(see, forget)
        @see = see
        @forget = forget
      end

      # By the id of the customer, or by that of an order of theirs.
      def look(customer) = @see.look(customer)
      def look_at_order(order) = @see.look_at_order(order)
      # Somebody said yes.
      def forget(customer) = @forget.call(customer)
    end

    # What is known of a customer, to put right on all of their orders at once.
    class CustomerForm
      # `right` answers _PutsCustomerRight.
      def initialize(right) = @right = right

      def look = @right.look
      def name(name) = @right.change(name:)
      def phone(phone) = @right.change(phone:)
      def write_down = @right.write_down
    end
  end
end
