# frozen_string_literal: true

module Bakery
  # What an ingredient comes in, such as a bag of 50 pounds: a word for one, a word for
  # several, and how much one holds in the ingredient's unit. `more` is what a later version of the app
  # says of it, which this one passes on.
  Package = Data.define(:one, :several, :holds, :more)

  class Package
    NOTHING = [] #: Array[untyped]
    NOTHING.freeze

    def initialize(one:, several:, holds:, more: NOTHING) = super

    # As the book has it.
    def to_field = [one, several, holds, *more]

    # A package as somebody names one. Without a word for several, it takes an s.
    def self.of(one, several, holds, more = NOTHING) = new(one, several.empty? ? "#{one}s" : several, holds, more)

    # Some of them in words, such as "2 bags".
    def count(number) = "#{number} #{number == 1 ? one : several}"
  end

  # Something the bakery bakes with: where it is kept, how much there is room for, what it
  # comes in, and `stock`, how much of it has ever come in, less what was lost. `correction` is how much of
  # that a count of its shelf added, or took off, and nil until somebody counted it. `contains`
  # has what somebody can be allergic to in it, and is nil until somebody says so.
  Ingredient = Data.define(:id, :name, :unit, :place, :stock, :room, :packages, :contains, :correction)

  class Ingredient
    def initialize(id:, name: "", unit: "", place: [], stock: 0, room: 10, packages: [], contains: nil, correction: nil) = super

    # The place that somebody wrote, such as "Storeroom, Bins", part by part.
    def self.place_in(text) = text.split(",").map(&:strip).reject(&:empty?)

    # What stands for one that the book has lost.
    UNKNOWN = "an ingredient that nobody knows"

    # What is in one that nobody is allergic to.
    NOTHING = [] #: Array[String]
    NOTHING.freeze
    BAG = Package.new("bag", "bags", 5)
    DOZEN = Package.new("dozen", "dozen", 12)
    # What the shelves of a bakery begin with: the name, the unit, the place, the room, the
    # packages, and what somebody can be allergic to in it.
    FIRST = [
      ["Flour", "lb", %w[Storeroom Bins], 60, [BAG.with(holds: 50)], ["Wheat"]], ["Almond Flour", "lb", %w[Storeroom Bins], 20, [BAG], ["Tree Nuts"]], ["Sugar", "lb", %w[Storeroom Bins], 50, [BAG.with(holds: 25)], NOTHING],
      ["Cocoa", "lb", ["Storeroom", "Top Shelf"], 8, [BAG], NOTHING], ["Walnuts", "lb", ["Storeroom", "Top Shelf"], 6, [BAG.with(holds: 2)], ["Tree Nuts"]], ["Butter", "lb", %w[Kitchen Refrigerator], 30, [Package.new("block", "blocks", 1)], ["Milk"]],
      ["Eggs", "", %w[Kitchen Refrigerator], 240, [DOZEN], ["Eggs"]], ["Lemons", "", %w[Kitchen Counter], 40, [DOZEN], NOTHING], ["Carrots", "lb", ["Kitchen", "Cold Drawer"], 15, [BAG], NOTHING]
    ].map { |name, unit, place, room, packages, contains| new(id: name.to_s.downcase.tr(" ", "-"), name:, unit:, place:, room:, packages:, contains:) }.freeze

    # How much a number of packages is, or the number itself with no package.
    def amount_of(number, package) = package ? number * package.holds : number

    # The ingredient once somebody found so much of it, where the book had another amount `on_shelf`. The difference is one
    # number for each ingredient, so that two who count at once don't take it off twice. It is the difference from what
    # was entered: what the shelf has of the `sample` comes and goes with that, so the count stays true without it, here
    # and on a device that never had it.
    def counted(found, on_shelf:, sample: 0) = with(correction: ((correction || 0) + found - on_shelf + sample).round(3))
  end
end
