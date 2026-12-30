# frozen_string_literal: true

require_relative "../bakery/clock"
require_relative "../bakery/not_kept"
require_relative "acts"
require_relative "bell"
require_relative "customers"
require_relative "deliveries"
require_relative "flavors"
require_relative "ingredients"
require_relative "orders"
require_relative "payments"
require_relative "settings"
require_relative "shelves"
require_relative "showpieces"
require_relative "staff"
require_relative "unit_of_work"

module Bakery
  # All that an open bakery has on record: a repository for each kind of thing, over one book. After a change, whoever made it and on
  # whichever device, it has them read again what that is about, and then rings the bell.
  class Records
    attr_reader :clock, :bell, :photos, :orders, :payments, :customers, :flavors, :ingredients, :deliveries, :showpieces, :shelves, :settings, :staff

    # `book` gives what is written in it, such as an order by its id, and has `write` and `put_back` to change
    # that. The interface _Book has all of it.
    # `photos` keeps pictures and gives them back by their names. `clock` gives the time.
    def initialize(book, photos:, clock: -> { Time.now })
      @book = book
      @photos = photos
      @clock = Clock.new(clock)
      @bell = Bell.new
      @work = work = UnitOfWork.new(self)
      @payments = Payments.new(book, work)
      @customers = Customers.new(book, work, bell)
      @flavors = Flavors.new(book, work)
      @deliveries = Deliveries.new(book, work)
      @orders = Orders.new(book, work, bell, clock: self.clock, customers:, flavors:, payments:)
      @ingredients = Ingredients.new(book, work, deliveries)
      @showpieces = Showpieces.new(book, work, flavors)
      @shelves = Shelves.new(ingredients, deliveries, orders)
      @settings = Settings.new(book, work)
      @staff = Staff.new(book, work)
      read_all
    end

    # The acts of somebody whose `history` undoes them, or without one, those that nothing undoes.
    def acts(history = nil) = Acts.new(@work, history)

    # Calls the block when something couldn't be kept, with the exception, after everybody
    # heard that all is as it was. Without a block, whoever wrote it gets the exception.
    def when_not_kept(&block) = @when_not_kept = block

    # Writes things into the book, by the kind and the id of each, and tells whoever watches. For each there is the
    # thing itself, such as an Ingredient, or those of its parts that are others now, by their names. One is gone
    # once it has `here: nil`. Returns what undoes that.
    def write(act, things) = tell(things.keys) { allowed && @book.write(act, things) }
    # Has things of the sample be the bakery's own from now on.
    def keep(act, things) = tell(things) { allowed && @book.keep(act, things) }
    def put_back(act, undo) = tell(undo.things.keys) { allowed && @book.put_back(act, undo) }

    # All that was done, for another device to take in.
    def changes = @book.changes
    # Takes in what was done on another device, all of it or nothing. Raises NotKept, since
    # nobody here did anything that they would have to hear of.
    def receive(changes) = @book.receive(changes) && tell(@book.things_in(changes)) { true }

    # Reads all of it again, after the book has less than before, or somebody may do more or less.
    def read_again
      bell.count
      read_all
      bell.ring(:orders)
      bell.ring_things(nil)
    end

    # Reads things again that the block changes in the book, and tells whoever watches. The
    # block gives nil when it changed nothing.
    def tell(things)
      change = yield or return
      changed, other_recipes = read(things)
      bell.ring(!other_recipes && things.all? { |kind, _| %w[delivery ingredient].include?(kind) } ? :pantry : :orders)
      others = changed.map { |id| ["order", id] } #: Array[thing]
      bell.ring_things(things | others)
      change
    rescue NotKept => e
      told = @when_not_kept or raise
      bell.ring(:orders)
      told.call(e)
      nil
    end

    private

    def allowed = staff.may_change? || raise(NotAllowed)
    def renew = [ingredients, shelves, staff].each(&:renew)

    def read_all
      renew
      flavors.renew
      [payments, customers, deliveries, orders].each(&:read_all)
    end

    # Reads again what a change to things can have changed. Returns the ids of the orders among that, and whether a recipe is
    # another one now.
    def read(things)
      bell.count
      renew
      ids = Hash.new { [] }.merge(things.group_by(&:first).transform_values { |some| some.map(&:last) }) #: Hash[String, Array[String]]
      payments.read(ids["payment"])
      deliveries.read(ids["delivery"])
      customers.read(ids["customer"])
      other_recipes = flavors.read(ids["flavor"], ids["ingredient"])
      orders.take_other_recipes if other_recipes
      [orders.read(ids["order"], payments: ids["payment"], customers: ids["customer"]), other_recipes]
    end
  end
end
