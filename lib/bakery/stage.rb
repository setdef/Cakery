# frozen_string_literal: true

module Bakery
  # How far along an order is, and what somebody does to move it on. `place` is where it comes among the
  # others.
  Stage = Data.define(:name, :act, :place)

  class Stage
    include Comparable

    ORDERED = new("Ordered", "Put in Oven", 0)
    BAKING = new("Baking", "Take out of Oven", 1)
    DECORATING = new("Decorating", "Finish Decorating", 2)
    READY = new("Ready", "Hand Over", 3)
    HANDED_OVER = new("Handed Over", nil, 4)
    ALL = [ORDERED, BAKING, DECORATING, READY, HANDED_OVER].freeze

    def self.named(name) = NAMED[name]

    # One of a later version of the app, of a cake that was `baked` or has yet to be. Nobody knows here
    # what comes next, and every cake can be handed over in the end.
    def self.of_later_version(name, baked:)
      raise ArgumentError, "#{name.inspect} is no name of a stage" unless name.is_a?(String) && !name.strip.empty?

      new(name, READY.act, baked ? 1.5 : 0.5)
    end

    NAMED = ALL.to_h { |stage| [stage.name, stage] }.freeze
    private_constant :NAMED

    # Whether this version of the app has it.
    def known? = NAMED.key?(name)
    # Two of a later version's can have one place.
    def <=>(other) = ([place, name] <=> [other.place, other.name]).to_i
    # The next stage, or nil after the last.
    def succ = known? ? ALL[ALL.take_while { |stage| stage <= self }.size] : HANDED_OVER
    def to_s = name
  end
end
