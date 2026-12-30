# frozen_string_literal: true

require_relative "../diary"
require_relative "../order"

module Bakery
  # Somebody orders a cake. Without a pickup, it is for noon on the first day with room.
  class TakeOrder
    # The first five are the repositories. `clock` answers `now` and `today`, and `acts` has each act count as one.
    def initialize(orders:, customers:, flavors:, payments:, settings:, clock:, acts:)
      @orders = orders
      @customers = customers
      @flavors = flavors
      @payments = payments
      @settings = settings
      @clock = clock
      @acts = acts
    end

    # An order that somebody has yet to fill in, which isn't in the book. Without a `cake` to begin with, the
    # bakery needs a flavor for one.
    def blank(cake = nil) = Order.new(number: @orders.next_number, customer: Customer.new(name: ""), pickup: noon, cake: cake || Cake.new(recipes: @flavors.all.first(1)), prices: @settings.prices)

    # Returns the id of the order. A customer with an id is one that the bakery knows.
    # `received` is what they pay now, in cents, and `paid` says that it is all.
    def call(customer: Customer.new(name: "New Customer"), paid: false, received: 0, **parts)
      order = blank.with(id: @orders.next_id, customer: customer.id ? customer : customer.with(id: @customers.next_id), **parts)
      cents = paid ? order.price : received
      @acts.act("New Order") do
        @orders.add(order)
        @customers.save(order.customer)
        @payments.save(order.payment(@payments.next_id, cents, @clock.now)) unless cents.zero?
      end
      order.id
    end

    private

    def noon
      # The kitchen has today's work to do already.
      date = Diary.new(@orders.schedule, @settings.working_day).first_with_room(@clock.today.next_day).date
      Time.new(date.year, date.month, date.day, 12)
    end
  end
end
