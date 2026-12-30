# frozen_string_literal: true

require_relative "oven"
require_relative "stage"

module Bakery
  # How far the work on an order is: its stage, and what baking has taken of each ingredient.
  # Of a cake that was baked, `since` is when it went into the oven, in seconds, `phases`
  # what it goes through there, and `baked` what the cake was like (Cake#dough). `more` is what a
  # later version of the app noted beside that, which this one passes on. The parts make sense only
  # together, so the book has them as one value.
  Work = Data.define(:stage, :used, :since, :phases, :baked, :more)

  class Work
    NOTHING = {} #: Hash[String, untyped]
    NOTHING.freeze

    def initialize(stage: Stage::ORDERED, used: {}, since: 0, phases: [], baked: nil, more: NOTHING) = super

    # The work once the cake is in the oven, which takes from the pantry on top of what a
    # cake before it took.
    def bake(cake, phases, time)
      with(stage: Stage::BAKING, used: used.merge(cake.takes) { |_, *amounts| amounts.sum }, since: time.to_i, phases:, baked: cake.dough)
    end

    # The work of a cake that needs some more minutes from a time on, also when it was done by then.
    # The minutes that it had count as whole ones, so that it has exactly so many left.
    def bake_on(minutes, time)
      past = minutes_in_oven(time)
      with(stage: Stage::BAKING, since: time.to_i - (past * 60), phases: [*phases, Phase.new("Bake", [past - length, 0].max + minutes)])
    end

    # Whether what was baked is another cake than one is now. A later version can note more of it than
    # this one knows, or note it in another way, and nobody can tell then.
    def of_another?(cake) = baked.is_a?(Array) && as_known(baked) != as_known(cake.dough)

    # How many minutes it is in the oven, and when they are over.
    def length = phases.sum(&:minutes)
    def done_at = Time.at(since + (length * 60))

    def minutes_in_oven(now) = [(now.to_i - since) / 60, 0].max

    # The work as it is at a time: a cake that is done goes on to be decorated by itself.
    def at(now) = stage == Stage::BAKING && minutes_in_oven(now) >= length ? with(stage: Stage::DECORATING) : self

    private

    # A dough with no more than two sides for each tier.
    def as_known(dough)
      sizes, shape, flavors = dough
      [[*sizes].map { |size| size.to_s.split(" × ").first(2) }, shape, flavors]
    end
  end
end
