# frozen_string_literal: true

require_relative "../bakery/order"
require_relative "../bakery/schedule"
require_relative "of_a_kind"
require_relative "order_labels"
require_relative "taken"

module Bakery
  # The repository of the orders. It has those of years at hand, and reads again only the ones that a change is about.
  class Orders
    include OfAKind

    # `bell` is the Bell that tells of each change. `customers`, `flavors`, and `payments` are the repositories of these.
    def initialize(book, work, bell, clock:, customers:, flavors:, payments:)
      @book = book
      @work = work
      @bell = bell
      @clock = clock
      @customers = customers
      @flavors = flavors
      @payments = payments
      @changed = []
    end

    # The order of an id as it stands, canceled or not, or nil, and whether there is one.
    def find(id) = @orders[id]&.then { |order| by_recipes_now(order) }
    def there?(id) = @orders.key?(id)
    def ids = @orders.keys
    def next_number = (@orders.each_value.map(&:number).max || 0) + 1

    # Those that stand, by their pickup, and the Schedule of them.
    def all = schedule.orders
    def schedule = @schedule ||= Schedule.new(@orders.values)
    # How many there are, for whoever asks often while years of them arrive.
    def how_many = @orders.each_value.count { |order| !order.canceled }
    # Whether nobody has ever ordered here.
    def empty? = @orders.empty?
    def canceled = among(@canceled)
    # Those with money to take or to give back, also canceled ones.
    def unsettled = among(@unsettled)
    # Those with cakes to bake, to decorate, or to hand over.
    def unfinished = among(@unfinished)

    # The ids of those of some customers. It goes through years of orders once, however many customers there are.
    def of_customers(customers)
      return [] if customers.empty?

      customers = customers.to_set
      @orders.each_value.select { |order| customers.include?(order.customer.id) }.map(&:id)
    end

    # Whoever has one that isn't of the sample, by their ids.
    def entered_for = @orders.each_value.reject { |order| sample?(order.id) }.map { |order| order.customer.id }.uniq

    # Whether the book has the cake of an order in the oven. By the clock it is done at some time, and
    # it goes on to be decorated, but somebody has to take it out all the same, and say so.
    def in_oven?(id) = @unfinished.include?(id) && @book.stage(id) == Stage::BAKING.name

    # What two devices wrote into one field of an order or its customer without knowing of
    # each other: the values that don't count, each with the id of whoever wrote it, by the name of
    # the field.
    def disagreements(order) = @book.others(kind, order.id).merge(@book.others("customer", order.customer.id.to_s)).reject { |_, others| others.empty? }

    # What their cakes take together, and how much of an ingredient went into those of the sample.
    attr_reader :taken

    def used_by_sample(ingredient) = @orders.each_value.sum { |order| sample?(order.id) ? order.used.fetch(ingredient, 0) : 0 }
    # The shapes of their cakes.
    def shapes = taken.shapes

    # Another number after each change to the bakery, for whoever remembers what they found.
    def version = @bell.version
    # The id of one that the last change was about, or nil when none of them is there.
    def changed_last = @changed.find { |id| there?(id) }

    # Writes all of a new one, with what the customer said of their allergies.
    def add(order) = @work.save(kind, order.id, Orders.whole(order))
    # Writes some parts of one, by their names, and leaves the others: nobody has looked at these, and to write them again would settle
    # whatever two devices don't agree on there.
    def save(order, *parts) = @work.save(kind, order.id, order.to_h.slice(*parts))

    def self.whole(order) = { here: true, **order.to_h.except(:id, :label, :received), allergies: order.allergies }

    # Has the cakes go on that are done by now, and tells of the time that went by, and of another day.
    def look_at_the_clock
      done = unfinished.reject { |order| order.work.at(@clock.now) == order.work }
      done.each { |order| read_one(order.id) }
      other = done.any? || @day != @clock.today
      @day = @clock.today
      @bell.count if other
      @bell.ring(:orders) if other
      @bell.ring(:oven)
    end

    def read_all
      @orders = {}
      @schedule = nil
      @changed = []
      @day = @clock.today
      @taken = Taken.new
      @unsettled = Set.new
      @unfinished = Set.new
      @canceled = Set.new
      numbers = @book.numbers
      @labels = OrderLabels.new(@book, numbers)
      time = @clock.now
      numbers.each { |id, number| take_in(id, number, time) }
    end

    # Reads those again that a change is about: some of them, by their ids, and those of some payments and customers. Returns the ids of
    # all that show otherwise for it, the first ones first.
    def read(orders, payments:, customers:)
      @changed = [*orders, *orders.flat_map { |id| @labels.namesakes(id) }, *@payments.orders(payments), *of_customers(customers)].uniq
      @changed.each { |id| read_one(id) }
    end

    # Puts the recipes as they are now into the orders that somebody is still at work on. The others get them as somebody asks for one,
    # since years of orders take longer than an act may.
    def take_other_recipes = @unfinished.each { |id| by_recipes_now(@orders.fetch(id)) }

    private

    def kind = "order"
    def among(ids) = ids.map { |id| @orders.fetch(id) }.sort_by(&:clock)

    # Puts an order as the book has it in the place of the one before.
    def read_one(id)
      before = @orders.delete(id)
      taken.take_out(before) if before
      [@unsettled, @unfinished, @canceled].each { |ids| ids.delete(id) }
      after = take_in(id, @book.number(id), @clock.now) if @book.here?(kind, id)
      @schedule&.exchange(before, after)
    end

    # Reads an order in the book, for whatever asks for it.
    def take_in(id, number, now)
      order = @orders[id] = @book.order(id, customers: @customers.by_id, label: @labels.of(id, number), received: @payments.received(id), now:) { |flavor| @flavors.known(flavor) }
      sort_out(order)
      taken.add(order)
      order
    end

    # Remembers which orders somebody has yet to do something about, among years of others.
    def sort_out(order)
      @unsettled << order.id if order.canceled ? !order.owed.zero? : !order.paid
      @unfinished << order.id if !order.canceled && order.stage < Stage::HANDED_OVER
      @canceled << order.id if order.canceled
    end

    # An order whose cake is of the recipes as they are now. Each is read once after a change, so
    # its parts tell it from the one before.
    def by_recipes_now(order) = order.cake.recipes.all? { |flavor| flavor.parts.equal?(@flavors.known(flavor.id).parts) } ? order : bake_anew(order)

    # Has an order's cake made by the recipes as they are now, by the names that it was sold
    # with. A cake that was baked took what it took.
    def bake_anew(order)
      anew = @orders[order.id] = order.with(cake: order.cake.with(recipes: order.cake.recipes.map { |flavor| @flavors.known(flavor.id).with(name: flavor.name, more: flavor.more) }))
      if order.to_bake?
        taken.take_out(order)
        taken.add(anew)
      end
      @schedule&.exchange(order, anew)
      anew
    end
  end
end
