# frozen_string_literal: true

require_relative "output"
require_relative "../common/output"
require_relative "../order"

module Bakery
  # Staff fill in a cake to show, one that they are proud of, with a name. The book has nothing of it until they write it down.
  class DraftShowpiece
    attr_accessor :name
    attr_reader :cake

    # A new one, perhaps `like` a cake that somebody ordered, whose message was for them. With an id, changes to the one there is.
    # `showpieces` is the repository of these, and `flavors` that of what the bakery bakes. `prices` has the price list, `clock` the
    # time, and `acts` has each act count as one.
    def initialize(id = nil, showpieces:, flavors:, prices:, clock:, acts:, like: nil)
      @showpieces = showpieces
      @flavors = flavors
      @prices = prices
      @clock = clock
      @acts = acts
      @before = id && showpieces.find(id)
      @name = @before&.name.to_s
      @cake = @before&.cake || like&.with(message: "") || Cake.new(recipes: flavors.all.first(1))
      @begun = [name, cake]
    end

    def change_cake(**parts)
      @cake = cake.changed(@flavors.all, **parts)
    end

    def new? = @before.nil?
    # Whether somebody would lose something with it.
    def changed? = [name, cake] != @begun
    # An order for the cake, which says what it would cost.
    def order = Order.quote(cake, @prices.prices, @clock.now)

    # Why it can't be written down yet, an Output::Trouble, or nil when it can.
    def trouble = (Output::Trouble.new(kind: :nameless) if name.strip.empty?)

    # Returns the id of the cake.
    def write_down
      id = @before&.id || @showpieces.next_id
      @acts.act(new? ? "New Showpiece" : "Change of Showpiece") { @showpieces.save(Idea.new(id:, name: name.strip, cake:)) }
      id
    end
  end
end
