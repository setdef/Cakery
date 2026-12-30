# frozen_string_literal: true

require_relative "../flavors"
require_relative "../ingredient"

module Bakery
  # Somebody begins a bakery, with what every one begins with, so that they can take an order at once.
  class BeginBakery
    # `ingredients`, `flavors`, and `orders` are the repositories. `acts` has each act count as one.
    def initialize(ingredients:, flavors:, orders:, acts:)
      @ingredients = ingredients
      @flavors = flavors
      @orders = orders
      @acts = acts
    end

    # Whether nobody has begun yet, so that somebody has to choose how: with an empty bakery, or with one to look around in.
    def new? = @flavors.all.empty? && @ingredients.all.empty? && @orders.all.empty?

    def call = put_back("Open the Bakery")

    # Puts the first shelves and flavors there that aren't, also for a bakery that lost them.
    def put_back(act = "Put Back First Flavors")
      @acts.act(act) do
        Ingredient::FIRST.each { |one| @ingredients.save(one) unless @ingredients.find(one.id) }
        FLAVORS.each_value { |one| @flavors.save(one) unless @flavors.find(one.id) }
      end
    end
  end
end
