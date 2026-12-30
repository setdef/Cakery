# frozen_string_literal: true

require_relative "../lib/main/core"
require_relative "looking"

# Puts together what the tests need of the pantry, as Main does it, and repositories that keep nothing on a disk.
module PantryParts
  # A StockPantry for the Records of a bakery.
  def self.stock(records, history:) = Bakery::StockPantry.new(shelves: records.shelves, ingredients: records.ingredients, deliveries: records.deliveries, acts: records.acts(history), clock: records.clock)

  # What a screen has: a controller and a view model, of a House.
  def self.house(records, history:, presenters: Bakery::Presenters::Mac.new) = Bakery::House.new(records, history:, presenters:)

  # The pantry as it is while more of the bakery is on its way, or while none is.
  def self.pantry(records, coming:)
    shown = Bakery::ViewModels::PantryRoom.new
    Bakery::SeePantry.new(shelves: records.shelves, orders: records.orders, flavors: records.flavors, permission: records.staff, coming: -> { coming }, output: Bakery::Presenters::MacPantryPresenter.new(shown)).look
    shown
  end

  # An output that keeps what it was told last, as it is.
  class Told
    attr_reader :last

    %i[pantry shelf entry].each { |name| define_method(name) { |told| @last = told } }
    def gone = @last = nil
  end

  # The repositories in memory. `book` has what was saved, by the kind and the id of each, and `acts` the names of the acts.
  class Memory
    attr_reader :book, :acts, :ingredients, :deliveries

    def initialize(now: Time.new(2027, 3, 1, 9))
      @book = { "ingredient" => {}, "delivery" => {} }
      @acts = []
      @now = now
      @ingredients = Things.new(@book.fetch("ingredient"))
      @deliveries = Came.new(@book.fetch("delivery"))
    end

    attr_reader :now

    def act(name)
      yield
      @acts << name
    end

    # What is on the shelves, with nothing taken by an order.
    def pantry
      came = @deliveries.all.group_by(&:ingredient).transform_values { |some| some.sum(&:amount) }
      Bakery::Pantry.new(@ingredients.all.map { |one| one.with(stock: came.fetch(one.id, 0) + (one.correction || 0)) }, used: {}, promised: {}, stocked: came.keys)
    end

    # How much of an ingredient, by its id, is of the sample alone.
    def of_sample(ingredient) = @deliveries.all.select { |one| one.sample && one.ingredient == ingredient }.sum(&:amount)

    def stock = Bakery::StockPantry.new(shelves: self, ingredients:, deliveries:, acts: self, clock: self)

    # A repository, whose things have ids.
    class Things
      def initialize(things) = @things = things
      def all = @things.values
      def find(id) = @things[id]
      def save(thing) = @things[thing.id] = thing
      alias save_count save
      def remove(id) = @things.delete(id)
    end

    # That of the deliveries.
    class Came < Things
      def next_id = "delivery-#{@things.size + 1}"
    end
  end
end
