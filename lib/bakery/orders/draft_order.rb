# frozen_string_literal: true

require_relative "output"
require_relative "../order"

module Bakery
  # Somebody fills in an order, and the book has nothing of it until they write it
  # down. What they wrote is then one change, to undo as one.
  class DraftOrder
    # What a draft can change.
    PARTS = %i[customer cake pickup notes photo rush discount allergies allergy_free].freeze

    # A draft of a new order, or with an EditOrder, of changes to the one in the book. A new one can
    # begin with a cake `like` that of another order or of a `showpiece`, each by its id. `steps`
    # remembers how to undo each step of the draft, as a history does an act, if there is one.
    #
    # `take` is a TakeOrder, and the four after that are the repositories. `photos` has the pictures, `cautions` is a Cautions, and
    # `permission` answers `may_change?`.
    def initialize(edit = nil, take:, orders:, customers:, flavors:, showpieces:, photos:, cautions:, permission:, steps: nil, like: nil, showpiece: nil)
      @edit = edit
      @take = take
      @orders = orders
      @customers = customers
      @flavors = flavors
      @showpieces = showpieces
      @photos = photos
      @cautions = cautions
      @permission = permission
      @steps = steps
      @watchers = []
      @before = edit&.order || take.blank(cake_of(like, showpiece))
      @order = @before
      @begun = state
    end

    # Begins with what somebody chose already, which isn't theirs to lose: a `customer`, by their id,
    # and a time.
    def begin_with(customer: nil, pickup: nil)
      customer = customer && @customers.find(customer)
      @order = @order.with(**{ customer:, pickup: }.compact)
      @begun = state
    end

    # Calls the block after each step.
    def watch(&block) = @watchers << block

    def new? = @edit.nil?
    def may_change? = @permission.may_change?
    def id = @order.id
    # It is there for as long as somebody fills it in.
    def there? = true

    # The order as it would be. One that somebody marks as paid is paid whatever it comes to.
    def order = @paid.nil? ? @order : @order.with(received: @paid ? @order.price : 0)

    def change(paid: @paid, **parts)
      step(parts.keys.first || :paid) do
        @paid = paid
        customer = parts[:customer]
        @order = @order.for_customer(customer) if customer && customer.id != @order.customer.id
        @order = @order.with(**parts)
      end
    end

    # Notes that the customer pays an amount of money now, or gets it `back`. Returns whether there is any.
    def settle(cents, back: false)
      return false unless cents.positive?

      step(:payment) do
        @order = order.with(received: order.received + (back ? -cents : cents))
        @paid = nil
      end
      true
    end

    # What LookUpOrder finds out about an order in the book: nobody has taken this one yet, and what the
    # customer pays is one sum.
    def taken_by = nil
    def payments = order.received.zero? ? [] : [Output::Payment.new(nil, order.received)]

    # What somebody has filled in by now, and back to that, to undo a step of it.
    def state = [@order, @paid]

    def state=(state)
      @order, @paid = state
    end

    def change_cake(**parts) = step(parts.keys.first) { @order = @order.with(cake: order.cake.changed(@flavors.all, **parts)) }
    # Adds a picture, by its bytes.
    def add_photo(bytes) = change(photo: @photos.put(bytes))
    def photo = order.photo&.then { |name| @photos[name] }
    # Each draft is filled in by itself, also one of an order that another draft is of.
    def photo_key = self
    def photo_moved = @watchers.each(&:call)

    # Another name in the place of a customer whom the bakery knows is somebody else's.
    def change_customer(**parts)
      another = new? && order.customer.id && parts.key?(:name)
      step(parts.keys.first) do
        @order = @order.for_customer(Customer.new(name: "")) if another
        @order = @order.with(customer: @order.customer.with(**parts))
        @order = @order.with(allergies: parts[:allergies], allergy_free: nil) if parts.key?(:allergies)
      end
    end

    # The same as EditOrder's.
    def say_allergy_free(free)
      step(:allergies) { @order = free ? @order.with(customer: @order.customer.with(allergies: []), allergies: [], allergy_free: true) : @order.with(allergy_free: nil) }
    end

    # Whether somebody would lose something with it.
    def changed? = state != @begun
    # A new order needs somebody to call out for.
    def complete? = !order.customer.name.strip.empty?
    def warnings = @cautions.of(as_written_down)
    # That the cake has to be baked anew once somebody writes this down, or nil.
    def anew = @cautions.anew(as_written_down)
    # What an order in the book has, and this one lacks before somebody takes it.
    def payable? = false
    def photo_to_come? = false

    # Why nobody here can take it, as AdvanceOrder has it, or nil.
    def hindrance = (:not_allowed unless may_change?)

    # Returns the id of the order.
    def write_down
      parts = order.to_h.slice(*PARTS)
      edit = @edit or return @take.call(**parts, received: order.received)

      parts[:paid] = order.paid
      before = { **@before.to_h, paid: @before.paid }
      changes = parts.reject { |part, value| before.fetch(part) == value }
      edit.change(**changes)
      edit.id
    end

    private

    # The cake that a new order begins with, or nil. Its message was for somebody else.
    def cake_of(like, showpiece)
      cake = (like ? @orders.find(like) : showpiece && @showpieces.find(showpiece))&.cake
      cake&.with(message: "")
    end

    # The order as it is once somebody writes this down. The cake can have gone into the oven since
    # they began.
    def as_written_down
      now = @edit && @orders.find(id) or return order
      order.with(work: (order.cake == @before.cake ? now : now.with_cake(order.cake)).work)
    end

    # Tells whoever watches of what the block changes, and remembers how to undo it. `part` is
    # what somebody changed, in their words for the Undo menu item.
    def step(part, act = part == :payment ? "Payment" : "Change of #{part.to_s.capitalize}", &)
      before = state
      yield
      return if state == before

      @steps&.record(act) { step(part, act) { self.state = before } }
      @watchers.each(&:call)
      nil
    end
  end
end
