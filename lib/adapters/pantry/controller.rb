# frozen_string_literal: true

require_relative "../../bakery/pantry/input"
require_relative "../common/controller"
require_relative "../typing/numbers"

module Bakery
  # What takes what somebody did on a screen, or what a screen asks, to a use case. A controller knows that by an interface
  # alone, and gets nothing back: what there is to see goes to the presenter.
  module Controllers
    # The shelves. What a screen has selected comes along by its id, or nil.
    class Pantry
      # `see` answers _SeesPantry.
      def initialize(see) = @see = see
      def look(selected = nil) = @see.look(selected)
    end

    # One shelf, by the id of its ingredient.
    class Shelf
      # `see` answers _SeesShelf.
      def initialize(see) = @see = see
      def look(id) = @see.look(id)
    end

    # What somebody fills in for a shelf.
    class ShelfEntry
      # `entry` answers _FillsInShelf.
      def initialize(entry)
        @entry = entry
        @numbers = Numbers.new
      end

      def look = @entry.look
      # Somebody chose what happened, by its place in the form.
      def choose(place) = @entry.choose(place)
      # Notes the number that somebody typed at a place. An empty text takes it back.
      def type(place, text) = @entry.enter(place, @numbers.read(place, text, @entry.unit(place)), unread: @numbers.unread(place))
      def write_down = @entry.write_down
    end

    # What somebody writes down of an ingredient. The pantry has none of it before `write_down`.
    class IngredientForm
      # `write` answers _WritesIngredient.
      def initialize(write) = @write = write

      def look = @write.look
      def name(name) = @write.change(name:)
      def unit(unit) = @write.change(unit:)
      # Where it is, such as "Storeroom, Bins".
      def place(place) = @write.change(place:)
      # Whether somebody said that there is nothing in it that people can be allergic to.
      def harmless(harmless) = @write.change(harmless:)
      # How much there is room for, as somebody types it.
      def room(text) = Numbers.new.then { |numbers| @write.enter_room(numbers.read(:room, text, @write.unit), unread: numbers.unread(:room)) }

      # What it comes in, each a word for `one`, a word for `several`, and how much one `holds`, as somebody types them.
      def packages(lines) = @write.change(packages: lines.map { |line| held(**line) })
      # Puts one at a place among them, or after them all, unless it is no good.
      def put_package(line, place = nil) = @write.put_package(held(**line), place)
      def remove_package(place) = @write.remove_package(place)
      def write_down = @write.write_down
      def drop = @write.drop

      private

      def held(one: "", several: "", holds: "")
        numbers = Numbers.new
        number = numbers.read(:holds, holds, @write.unit)
        Input::Held.new(one:, several:, holds: number, unread: numbers.unread(:holds))
      end
    end
  end
end
