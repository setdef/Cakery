# frozen_string_literal: true

module Bakery
  # What the cakes of all orders take together.
  class Taken
    # How much of each ingredient, by its id, went into cakes that were baked, and how much all orders take.
    attr_reader :used, :promised

    def initialize
      @used = Hash.new(0)
      @promised = Hash.new(0)
      # How many orders have a cake of each shape.
      @shapes = Hash.new(0)
    end

    # The shapes that somebody ordered here.
    def shapes = @shapes.keys

    # Counts an order, or takes it out again.
    def add(order) = count(order, 1)
    def take_out(order) = count(order, -1)

    private

    def count(order, times)
      shape = order.cake.shape
      @shapes.delete(shape) if (@shapes[shape] += times).zero?
      order.used.each { |ingredient, amount| @used[ingredient] += times * amount }
      order.takes.each { |ingredient, amount| @promised[ingredient] += times * amount }
    end
  end
end
