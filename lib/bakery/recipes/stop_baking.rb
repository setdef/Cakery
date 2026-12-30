# frozen_string_literal: true

require_relative "../flavors"

module Bakery
  # The bakery bakes a flavor no more. The orders for it stay.
  class StopBaking
    # `flavors` is the repository of these, and `acts` has each act count as one.
    def initialize(flavors:, acts:)
      @flavors = flavors
      @acts = acts
    end

    # Whether it can. A cake needs a flavor, so the last one stays.
    def droppable?(id) = @flavors.all.size > 1 && !@flavors.find(id).nil?

    def drop(id)
      raise ArgumentError, "a cake needs a flavor" unless droppable?(id)

      @acts.act("Drop Flavor") { @flavors.remove(id) }
    end
  end
end
