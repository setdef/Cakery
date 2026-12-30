# frozen_string_literal: true

module Bakery
  # How large a tier is, in inches: how far across, and how deep where that differs, as in a
  # sheet of 9 by 13. `more` is what a later version of the app says of it, such as a third side, which
  # this one passes on.
  Size = Data.define(:across, :deep, :more)

  class Size
    NOTHING = [] #: Array[untyped]
    NOTHING.freeze
    # What sheet cakes usually measure, from the quarter sheet up.
    SHEETS = [[9, 13], [13, 18], [18, 26]].freeze

    def initialize(across:, deep: nil, more: NOTHING)
      raise ArgumentError, "a tier is larger than nothing" unless across.positive? && (deep.nil? || deep.positive?)

      super
    end

    # A size by its one side or its two.
    def self.of(sides) = new(across: sides.fetch(0), deep: sides[1], more: sides.drop(2))
    # What a book has of a size.
    def sides = more.empty? ? [across, deep].compact : [across, deep, *more]
    # By its longer side.
    def widest = [across, deep].compact.max

    # The sizes of so many tiers of a shape, from the top, until somebody says others.
    def self.usual(tiers, shape) = Array.new(tiers) { |index| USUAL.fetch(shape, ROUNDS).fetch(index) { raise ArgumentError, "nobody stacks #{tiers} tiers" } }

    # Reads the sizes that somebody wrote from the top, such as "6, 9" or "9 x 13". Gives nil
    # for a text that isn't one. A tier that says the same as it does `now` stays as it is.
    def self.read(text, now = [])
      sizes = text.downcase.split(/[,;]|\band\b/).map(&:strip).reject(&:empty?).each_with_index.map do |size, at|
        same = now[at]
        next same if same.to_s == size

        sides = size.sub(/\s*(inch(es)?|in\.?|["”])\z/, "").split(/\s*(?:x|×|by)\s*/, -1)
        break unless sides.size.between?(1, 2) && sides.all? { |side| side.match?(/\A\d+(\.\d+)?\z/) && side.to_f.positive? }

        of(sides.map { |side| side.to_f.then { |number| (number % 1).zero? ? number.to_i : number } })
      end
      sizes if sizes&.size&.between?(1, ROUNDS.size)
    end

    # Sizes as somebody writes them.
    def self.write(sizes) = sizes.join(", ")

    def to_s = sides.grep(Numeric).join(" × ")
    # The size that goes under this one.
    def larger = Size.new(across + 3, deep&.+(3))

    # How much cake there is in it beside a round tier of so many inches. One with a `round`
    # edge has less in it than a square one.
    def share(inches, round:) = across * (deep || across) * (round && deep.nil? ? Math::PI / 4 : 1) / (inches * inches * Math::PI / 4)

    ROUNDS = Array.new(12) { |index| new(6 + (3 * index)) }.freeze
    USUAL = { "Sheet" => Array.new(12) { |index| of(SHEETS[index] || [18, 26]) }.freeze }.freeze
    private_constant :ROUNDS, :USUAL
  end
end
