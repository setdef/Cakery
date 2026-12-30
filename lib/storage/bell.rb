# frozen_string_literal: true

module Bakery
  # Rings after each change to the bakery, whoever made it and on whichever device.
  class Bell
    def initialize
      @heard = []
      @heard_things = []
      @version = 0
    end

    # How often anything has changed, for whoever remembers what they found.
    attr_reader :version

    # Calls the block after each change, with what changed: :orders, :pantry, or :oven, or :photo when a picture for an order is on its
    # way, or no longer is.
    def watch(&block) = @heard << block
    # Calls the block after each change with the kinds and the ids of what it changed, the orders
    # that show otherwise for it among them, or with nil when anything can be another.
    def watch_things(&block) = @heard_things << block

    # Something is another from now on, and `ring` comes once all of it is.
    def count = @version += 1
    def ring(what) = @heard.each { |heard| heard.call(what) }
    def ring_things(things) = @heard_things.each { |heard| heard.call(things) }
  end
end
