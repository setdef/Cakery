# frozen_string_literal: true

module Bakery
  # How some words of a message look, as far as that differs from the rest of it: a Color or nil,
  # how large they are, where 1 is as large as the rest, and names of STYLES. `more` is what a
  # later version of the app says of them, also of these three in a way that this one can't read, and
  # `beside` what it has after the look. This one passes both on.
  Look = Data.define(:color, :size, :style, :more, :beside)

  class Look
    STYLES = %w[bold italic underline].freeze
    # What somebody can choose here. Smaller letters can't be piped, and larger ones leave the others no
    # room. A later version can have others.
    SIZES = (0.5..3.0)
    # The sizes that can be drawn at all.
    DRAWN = (0.01..100)

    def initialize(color: nil, size: 1.0, style: [], more: {}, beside: [])
      size = size.to_f
      super
    end

    # What somebody chooses takes the place of what this version couldn't read.
    def with(**parts) = super(more: more.except(*parts.keys.map(&:to_s)), **parts)

    def bold? = style.include?("bold")
    def italic? = style.include?("italic")
    def underline? = style.include?("underline")

    # As a field of the book has it, without what is as in the rest of the message.
    def to_field = { **(color ? { "color" => color.to_field } : {}), **(size == 1.0 ? {} : { "size" => size }), **(style.empty? ? {} : { "style" => style }), **more }

    # The Look of such a field, and of what comes after it.
    def self.of(field, beside = [])
      color, size, style = field.values_at("color", "size", "style")
      known = { color: (Color.of(color) if color.is_a?(Array) && color.size > 2 && color.first(3).all? { |one| number?(one) }), size: (size if number?(size) && DRAWN.cover?(size)),
                style: (style if style.is_a?(Array) && style.all?(String)) }.compact
      new(**known, more: field.compact.except(*known.keys.map(&:to_s)), beside:)
    end

    def self.number?(one) = (one.is_a?(Integer) || one.is_a?(Float)) && one.finite?
    private_class_method :number?

    PLAIN = new
  end

  # The words of a message, in pieces that each have a Look.
  class Lettering
    # Some words, with their look.
    Piece = Data.define(:words, :look)

    attr_reader :pieces

    def self.plain(words) = new([Piece.new(words, Look::PLAIN)])

    # What a field of the book says, for the message beside it. Of a field that isn't in a form
    # that this version knows, only the message shows, and the field stays as it is.
    def self.of(field, message)
      return new([Piece.new(message, Look::PLAIN)], unread: field) unless field.is_a?(Array) && field.all? { |one| one.is_a?(Array) && one[0].is_a?(String) && one[1].is_a?(Hash) }

      new(field.map { |words, look, *beside| Piece.new(words, Look.of(look, beside)) }).for(message)
    end

    # Neighbors that look alike are one piece. `unread` is a field that this version can't read.
    def initialize(pieces, unread: nil)
      alike = pieces.reject { |piece| piece.words.empty? }.slice_when { |one, other| one.look != other.look }
      @pieces = alike.map { |some| Piece.new(some.map(&:words).join, some.fetch(0).look) }.freeze
      @unread = unread
      freeze
    end

    def words = pieces.map(&:words).join
    def plain? = pieces.all? { |piece| piece.look == Look::PLAIN }

    # The field for the book, or nil for a message without a look of its own.
    def to_field = @unread || (plain? ? nil : pieces.map { |piece| [piece.words, piece.look.to_field, *piece.look.beside] })

    # The same for another message. Whole words that are the same from the beginning on, or from
    # the end, keep their look. Nobody gave the others one.
    def for(message)
      return self if message == words
      return Lettering.new([Piece.new(message, Look::PLAIN)], unread: @unread) if @unread

      before = words.split(/(\s+)/)
      after = message.split(/(\s+)/)
      first = alike(before, after)
      last = alike(before.drop(first).reverse, after.drop(first).reverse)
      from, to = after.first(first).join.size, after.last(last).join.size
      Lettering.new([*part(0, from), Piece.new(message[from, message.size - from - to].to_s, Look::PLAIN), *part(words.size - to, to)])
    end

    # The same after somebody typed: what is new looks as the letter before it, as in any text.
    def typed(message)
      return self.for(message) if @unread

      # A flag is two characters, and a family up to seven, that nobody can type apart.
      before, after = words.grapheme_clusters, message.grapheme_clusters
      first = alike(before, after)
      last = [alike(before.reverse, after.reverse), [before.size, after.size].min - first].min
      from, to = before.first(first).join.size, before.last(last).join.size
      look = (part([from - 1, 0].max, 1).first || pieces.first)&.look || Look::PLAIN
      Lettering.new([*part(0, from), Piece.new(message[from, message.size - from - to].to_s, look), *part(words.size - to, to)])
    end

    # The same with the look that the block gives for that of so many letters from a place on. Once
    # that gives them another size, letters that are all of one are as large as the rest, whichever it is.
    def painted(from, size)
      before = part(from, size)
      after = before.map { |piece| Piece.new(piece.words, yield(piece.look)) }
      painted = [*part(0, from), *after, *part(from + size, words.size - from - size)]
      one_size = [before, after].map { |pieces| pieces.map { |piece| piece.look.size } }.uniq.size > 1 && painted.map { |piece| piece.look.size }.uniq.one?
      Lettering.new(one_size ? painted.map { |piece| Piece.new(piece.words, piece.look.with(size: 1.0)) } : painted)
    end

    # Only so many letters from a place on.
    def between(from, size) = Lettering.new(part(from, size))

    def ==(other) = other.is_a?(Lettering) && pieces == other.pieces && to_field == other.to_field
    alias eql? ==
    def hash = [pieces, to_field].hash

    private

    def alike(some, others) = some.zip(others).take_while { |one, other| one == other }.size

    # The pieces of so many letters from a place on.
    def part(from, size)
      at = 0
      pieces.filter_map do |piece|
        first = [from - at, 0].max
        last = [from + size - at, piece.words.size].min
        at += piece.words.size
        Piece.new(piece.words[first...last].to_s, piece.look) if last > first
      end
    end
  end
end
