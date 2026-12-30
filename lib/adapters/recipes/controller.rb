# frozen_string_literal: true

require_relative "../../bakery/recipes/input"
require_relative "../common/controller"
require_relative "../typing/numbers"

module Bakery
  module Controllers
    # The flavors that the bakery bakes. What a screen has selected comes along by its id, or nil.
    class Recipes
      # `see` answers _SeesSelected, and `stop` _StopsBaking.
      def initialize(see, stop)
        @see = see
        @stop = stop
      end

      def look(selected = nil) = @see.look(selected)
      def drop(id) = @stop.drop(id)
    end

    # What somebody writes down of a flavor. The bakery has none of it before `write_down`.
    class RecipeForm
      # `write` answers _WritesRecipe.
      def initialize(write) = @write = write

      def look = @write.look
      def name(name) = @write.change(name:)
      # The method, as a text with a step on each line.
      def steps(text) = @write.change(steps: text)
      # How wide the round tier is that the amounts are for. An empty text says that every tier takes the same.
      def inches(text) = Numbers.new.then { |numbers| @write.enter_inches(numbers.read(:inches, text), unread: numbers.unread(:inches)) }

      # What a tier takes, each line with the `name` of an ingredient, the `amount`, and the `unit` of one that is new, as somebody types them.
      def lines(lines) = @write.change(lines: lines.map { |line| taken(**line) })

      # How much a tier takes of an ingredient, by its name. An empty text takes the ingredient away.
      def take(name, text)
        taken = taken(name:, amount: text)
        @write.take(name, taken.amount, unread: taken.unread)
      end

      # Adds a line, unless it is no good.
      def add(line) = @write.add(taken(**line))
      def write_down = @write.write_down

      private

      def taken(name: "", amount: "", unit: "")
        numbers = Numbers.new
        unit = unit_for(name, amount, unit)
        number = numbers.read(:amount, amount, unit)
        Input::Taken.new(name:, amount: number, unit:, unread: numbers.unread(:amount))
      end

      # What the amount counts. Whoever writes 4 oz of something new has said its unit.
      def unit_for(name, amount, unit)
        return @write.unit_of(name) if @write.known?(name)

        unit.strip.empty? ? Typed.unit(amount) : unit
      end
    end
  end
end
