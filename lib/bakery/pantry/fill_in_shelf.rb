# frozen_string_literal: true

require_relative "output"
require_relative "telling_shelves"
require_relative "stock_pantry"

module Bakery
  # Somebody fills in what came in for a shelf, what they counted on it, or what was lost,
  # as they read it off: a number of each package, and what is loose. They see what the
  # shelf will have, and the pantry has none of it until they write it down.
  class FillInShelf
    # What there is to write down.
    WAYS = %i[came_in counted lost].freeze

    attr_reader :way

    # `pantry` is a StockPantry, and `output` answers `entry` with an Output::ShelfEntry.
    def initialize(pantry, key, output:, way: :came_in)
      @pantry = pantry
      @output = output
      @ingredient = pantry.ingredient(key)
      # What is loose comes after the packages.
      @places = [*@ingredient.packages, nil]
      @numbers = {}
      @unread = {}
      self.way = way
    end

    def way=(way)
      raise ArgumentError, "nothing on a shelf is #{way}" unless WAYS.include?(way)

      @way = way
    end

    # The same by the place of a way among WAYS. Like `enter`, it tells `output` what became of the form.
    def choose(place)
      self.way = WAYS.fetch(place)
      look
    end

    # Notes a number at a place: of the packages, or after them, of what is loose. A nil takes back what
    # somebody entered. With `unread`, that was a text that is no number, and nobody can write down less than
    # what they typed.
    def enter(place, number, unread: nil)
      package = @places.fetch(place)
      number ? @numbers[package] = number : @numbers.delete(package)
      unread ? @unread[place] = unread : @unread.delete(place)
      look
    end

    # Tells `output` how it stands.
    def look
      @output.entry(Output::ShelfEntry.new(name: @ingredient.name, unit: @ingredient.unit, packages: TellingShelves.packages(@ingredient), way:, before:, after:, begun: @numbers.any? || @unread.any?, complete: complete?, unread: @unread.each_value.first))
    end

    # The unit of the number at a place, or nil for one that counts packages.
    def unit(place) = @places.fetch(place) ? nil : @ingredient.unit

    def write_down
      case way
      when :came_in then @pantry.take_in(@ingredient.id, @numbers)
      when :lost then @pantry.take_off(@ingredient.id, @numbers)
      else @pantry.count(@ingredient.id, @numbers.fetch(nil, 0), @numbers.except(nil))
      end
    end

    private

    def before = @pantry.after(@ingredient.id, 0)

    def after
      sum = @numbers.sum { |package, number| @ingredient.amount_of(number, package) }
      { came_in: before + sum, lost: before - sum }.fetch(way, sum).round(3)
    end

    # Whether there is something to write down. A shelf that somebody counted can be empty.
    def complete? = @unread.empty? && (way == :counted ? @numbers.any? : @numbers.values.any?(&:positive?)) && !after.negative?
  end
end
