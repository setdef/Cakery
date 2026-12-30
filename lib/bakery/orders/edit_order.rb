# frozen_string_literal: true

require_relative "../order"

module Bakery
  # Somebody changes an order of the book, takes money for it, or cancels it. Each act can be undone.
  class EditOrder
    attr_reader :id

    # The first four are the repositories. `photos` has the pictures, `bell` tells everybody of a change, `clock` answers `now`, and `acts`
    # has each act count as one.
    def initialize(id, orders:, customers:, flavors:, payments:, photos:, bell:, clock:, acts:)
      @id = id
      @orders = orders
      @customers = customers
      @flavors = flavors
      @payments = payments
      @photos = photos
      @bell = bell
      @clock = clock
      @acts = acts
    end

    # False once somebody undid taking it.
    def there? = @orders.there?(id)
    # The order as it stands.
    def order = @orders.find(id) || raise(KeyError, "no order #{id}")

    # Changes parts of the order, and leaves the rest as it stands. With `paid`, takes what
    # the customer owes, or gives back all that they paid.
    def change(**parts)
      raise ArgumentError, "an order goes to another stage by AdvanceOrder" if parts.key?(:work)

      change_as(parts.keys.first, { **others(parts[:customer]), **parts })
    end

    def change_cake(**parts) = change_as(parts.keys.first, { cake: order.cake.changed(@flavors.all, **parts) })
    def change_customer(**parts) = change_as(parts.keys.first, { customer: order.customer.with(**parts), **(parts.key?(:allergies) ? { allergies: parts[:allergies], allergy_free: nil } : {}) })

    # Notes that the customer said that they are allergic to nothing, or takes that back.
    def say_allergy_free(free) = change_as(:allergies, free ? { customer: order.customer.with(allergies: []), allergies: [], allergy_free: true } : { allergy_free: nil })

    # Adds a picture, by its bytes, in the place of the one before. `change(photo: nil)` lets
    # go of it.
    def add_photo(bytes) = change(photo: @photos.put(bytes))
    # What PhotosOnTheWay knows the order by, and hears once a picture is on its way, or no longer.
    def photo_key = id
    def photo_moved = @bell.ring(:photo)

    # Takes an amount of money, or gives it `back`. Returns whether there was any.
    def settle(cents, back: false) = cents.positive? && (write("Payment", {}, back ? -cents : cents) || true)

    # Cancels it, or has a canceled one cost another fee.
    def cancel(fee: order.usual_fee) = write(order.canceled ? "Change of Fee" : "Cancel Order", { fee: order.cancel(fee).fee })
    # Takes up an order again that somebody canceled.
    def reinstate = write("Reinstate Order", { fee: nil })

    private

    # `part` is what somebody changed, in their words for the Undo menu item.
    def change_as(part, parts)
      wanted = parts.fetch(:paid, order.paid)
      cents = wanted ? order.owed : -order.received
      write("Change of #{part.to_s.capitalize}", parts.except(:paid), wanted == order.paid ? 0 : cents)
    end

    # The parts that go with another customer, who has yet to be asked for this cake.
    def others(customer)
      return {} if customer.nil? || customer.id == order.customer.id

      order.for_customer(customer).then { |one| { allergies: customer.allergies, allergy_free: one.allergy_free } }
    end

    # Saves parts of the order, and a payment when it isn't of nothing.
    def write(act, parts, cents = 0)
      before = order
      customer = parts[:customer]&.then { |one| whose(one, before) }
      parts = { **parts, customer: } if customer
      cake = parts[:cake]
      after = (cake ? before.with_cake(cake) : before).with(**parts)
      @acts.act(act) do
        # What becomes of the work on it is written only where another cake changes that.
        @orders.save(after, *parts.keys, *(after.work == before.work ? [] : [:work]))
        @customers.save(customer) if customer
        @payments.save(before.payment(@payments.next_id, cents, @clock.now)) unless cents.zero?
      end
    end

    # The customer of the order, once somebody wrote other things about them there. Another name
    # is another person's when the customer has other orders, and theirs put right otherwise.
    # An order of the sample is no reason to take the customer of an entered one for two.
    def whose(customer, order)
      known = order.customer
      return customer if customer.id && (customer.id != known.id || customer.name == known.name)

      others = @orders.of_customers([known.id.to_s]) - [order.id]
      others = others.reject { |one| @orders.sample?(one) } unless @orders.sample?(id)
      customer.id.nil? || others.any? ? customer.with(id: @customers.next_id) : customer
    end
  end
end
