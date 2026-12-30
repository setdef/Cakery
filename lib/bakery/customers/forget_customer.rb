# frozen_string_literal: true

module Bakery
  # A customer asks the bakery to delete what it has on them. It keeps their orders, for the
  # money and the pantry, without a name, a phone, a message, notes, or a photo. Nothing
  # undoes this, so ask first.
  class ForgetCustomer
    # `orders` and `customers` are the repositories. `clock` answers `today`, and `permission` answers `may_change?`.
    # `keeper` has `forget`, which takes the words out of all that is kept (Folder), or is nil
    # where nothing is. `history` has `clear`, since what it remembers has the words too.
    def initialize(orders:, customers:, clock:, permission:, keeper:, history: nil)
      @orders = orders
      @customers = customers
      @clock = clock
      @permission = permission
      @keeper = keeper
      @history = history
    end

    # The id of the customer of an order, or nil once somebody undid taking it.
    def customer_of(order) = @orders.find(order)&.customer&.id
    def name(customer) = @customers.known(customer).name
    # Whether whoever has this device can have a customer forgotten at all: there is something left of them, and the bakery is kept where it
    # can go from.
    def possible?(customer) = (@keeper ? true : false) && @permission.may_change? && !@customers.forgotten?(customer)

    # When a customer comes for the next cake that they have ordered, or nil. Until then, the bakery has to know whose it
    # is, how to call them, and what they are allergic to.
    def waits_for(customer) = @orders.unfinished.select { |order| order.customer.id == customer && order.date >= @clock.today }.map(&:pickup).min

    # Returns whether they are forgotten: not while a cake of theirs is still to come, nor where nothing is kept that they
    # could be forgotten in.
    def call(customer)
      keeper = @keeper or return false
      return false if !possible?(customer) || waits_for(customer)

      keeper.forget("Forget Customer", customer, @orders.of_customers([customer]))
      @history&.clear
      true
    end
  end
end
