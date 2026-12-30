# frozen_string_literal: true

require_relative "flavors"
require_relative "lettering"
require_relative "size"

module Bakery
  # A color of icing, by the amounts of red, green, and blue in it, each from 0 to 1. A later version of
  # the app can go past that, for a screen that shows more colors, and say `more` of it. This one passes
  # both on.
  Color = Data.define(:red, :green, :blue, :more)

  class Color
    NOTHING = [] #: Array[untyped]
    NOTHING.freeze

    def initialize(red:, green:, blue:, more: NOTHING) = super
    def self.of(parts) = parts.then { |red, green, blue, *more| new(red:, green:, blue:, more:) }

    # As the book has it.
    def to_field = [red, green, blue, *more]

    # Whether light letters read better on it than dark ones.
    def dark? = (0.3 * red) + (0.59 * green) + (0.11 * blue) < 0.55

    # The color as a style sheet has it, such as #ffd9e0.
    def to_s = format("#%02x%02x%02x", *[red, green, blue].map { |amount| (amount.clamp(0, 1) * 255).round })
  end

  # What somebody bakes: a cake's look and what is in it. Two cakes with the same
  # parts are the same cake, and `with` gives another cake. `sizes` has the Size of each
  # tier, from the top. `recipes` has the Flavors, by the names that the cake was ordered
  # with. `lettering` has the message in pieces that each have a look, all in one font.
  Cake = Data.define(:sizes, :shape, :recipes, :icing, :message, :font, :piping, :lettering)

  # A cake that the bakery shows as an idea, by a name.
  Idea = Data.define(:id, :name, :cake)

  class Cake
    # What this version of the app offers. A cake can have more tiers, or more elaborate piping, that
    # somebody chose in a later one. More than twelve is more than anybody stacks.
    TIERS = (1..12)
    # The shapes that a bakery begins with.
    SHAPES = %w[Round Square Heart Sheet].freeze
    # Those without corners. Any other has some.
    ROUND = %w[Round Heart Oval Petal].freeze
    # The same for how elaborate the piping is, from none to swags, rosettes, and a crown of rosettes.
    PIPING = (0..5)

    # A shape by the name that `known` has for it, whatever its case.
    def self.shape(text, known) = known.find { |one| one.casecmp?(text.strip) } || text.strip.sub(/\A\p{Ll}/, &:upcase)

    # A cake of flavors that every bakery begins with, by their names.
    def self.of(*flavors, **parts) = new(recipes: flavors.map { |flavor| FLAVORS.fetch(flavor) }, **parts)

    class << self
      alias of_sizes new

      # With `tiers` in the place of `sizes`, the tiers have the usual ones.
      def new(tiers: 1, shape: "Round", sizes: nil, **parts) = of_sizes(shape:, sizes: sizes || Size.usual(tiers, shape), **parts)
    end

    def initialize(sizes:, shape:, recipes: [FLAVORS.fetch("Vanilla")], icing: Color.new(1.0, 0.96, 0.88), message: "", font: "Snell Roundhand", piping: 1, lettering: nil)
      raise ArgumentError, "a cake has a tier" if sizes.empty?
      raise ArgumentError, "a cake has a shape" if shape.strip.empty?
      raise ArgumentError, "piping goes from #{PIPING.min} up, and not to #{piping}" if piping < PIPING.min
      raise ArgumentError, "a cake needs a flavor" if recipes.empty?

      # Whoever gives it another message gives no look to the words of that.
      lettering = lettering&.for(message)
      lettering = nil if lettering && lettering.to_field.nil?
      super
    end

    # Nearly no message has a look, and years of orders have a cake each. So a plain one is made only
    # for whoever asks.
    alias given_lettering lettering
    def lettering = given_lettering || Lettering.plain(message)

    # With other `tiers`, the ones that stay keep their sizes. With another shape, sizes that
    # nobody chose are the usual ones of that.
    def with(tiers: nil, **parts)
      parts[:sizes] ||= Size.usual(sizes.size, parts[:shape]) if parts[:shape] && usual?
      sizes = parts.fetch(:sizes, self.sizes)
      parts[:sizes] = Array.new([tiers, TIERS.max].min) { |index| sizes[index] || Array.new(index - sizes.size + 1).reduce(sizes.last) { |size, _| size.larger } } if tiers&.positive?
      super(**parts)
    end

    # The cake with some parts changed. `flavors` has the names of what it is made of, each one that is `baked` here, or that the cake
    # has already, since nobody has to bake that any more.
    def changed(baked, flavors: nil, **parts)
      recipes = flavors ? flavors.map { |name| [*self.recipes, *baked].find { |flavor| flavor.name == name } || raise(KeyError, "nobody bakes #{name} here") } : self.recipes
      with(recipes:, **parts)
    end

    def tiers = sizes.size
    # Whether nobody chose the sizes of its tiers.
    def usual? = TIERS.cover?(tiers) && sizes == Size.usual(tiers, shape)

    # The sizes of its tiers as the bakery writes them, or nothing where nobody chose them.
    def odd_sizes = usual? ? "" : Size.write(sizes)

    # The names of the flavors.
    def flavors = recipes.map(&:name)

    # How wide each tier is, from the top, by its longer side.
    def tier_inches = sizes.map(&:widest)
    def round? = ROUND.include?(shape)

    # The flavor of each tier, from the top. The tiers take turns with the flavors.
    def tier_flavors = Array.new(tiers) { |index| recipes.fetch(index % recipes.size) }

    # How much it takes of each ingredient, by the id of that.
    def takes = sizes.each_with_index.flat_map { |size, index| tier_flavors.fetch(index).takes_for(size, round: round?).to_a }.group_by(&:first).transform_values { |amounts| amounts.sum(&:last) }

    # What somebody can be allergic to in it, as far as anybody said.
    def contains = Allergens.in_order(recipes.flat_map(&:allergens))

    # What is in it of which nobody has said that.
    def unsaid = recipes.reject(&:known?).flat_map { |flavor| flavor.takes.any? ? flavor.unsaid : [flavor.name] }.uniq

    # What makes it another cake to bake: the sizes of its tiers, its shape, and the ids of its
    # flavors.
    def dough = [sizes.map(&:to_s), shape, recipes.map(&:id)]
  end
end
