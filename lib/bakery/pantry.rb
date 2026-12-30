# frozen_string_literal: true

require_relative "ingredient"

module Bakery
  # What is on the shelves. An order takes its share as soon as somebody writes it down,
  # so that nothing is promised twice, and the shelf has it until the cake is baked.
  class Pantry
    LOW = 0.25

    attr_reader :ingredients

    # `used` and `promised` have how much the cakes that were baked, and all orders, take of
    # each ingredient, by its id. `stocked` has the ids of those that somebody ever put on
    # their shelf, or counted.
    def initialize(ingredients, used:, promised:, stocked:)
      @ingredients = ingredients
      @stocked = stocked
      @used = used
      @promised = promised
    end

    # An ingredient by its id, or by its name.
    def [](key) = ingredients.find { |one| one.id == key } || ingredients.find { |one| one.name == key } || raise(KeyError, "the pantry has no #{key}")

    # How much of it somebody finds on its shelf.
    def on_shelf(key) = less(self[key], @used)
    # How much the orders leave of it. Less than nothing is how much is missing.
    def left(key) = less(self[key], @promised)

    # How full its shelf is with what the orders leave, from 0 to 1.
    def level(key) = (left(key) / self[key].room.to_f).clamp(0.0, 1.0)

    # Whether somebody has to buy more of it: what runs out, and what the orders take more of
    # than there is. A shelf that nobody has filled yet lacks nothing before an order needs it.
    def low?(key) = left(key).negative? || (@stocked.include?(self[key].id) && level(key) < LOW)
    # The names of what somebody has to buy.
    def low = ingredients.select { |one| low?(one.id) }.map(&:name)

    private

    # Rounded, since tenths don't add up exactly.
    def less(ingredient, taken) = (ingredient.stock - taken.fetch(ingredient.id, 0)).round(3)
  end
end
