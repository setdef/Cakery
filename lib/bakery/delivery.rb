# frozen_string_literal: true

module Bakery
  # Some of an ingredient that came in, by the id of that, or less than nothing for what was lost, and when, in seconds.
  # `packages` is how somebody read it off: a number, a word for one, and how much one holds, or nil. `sample` is whether
  # it goes with the sample. Two that come in at once both count, so each is a thing by itself.
  Delivery = Data.define(:id, :ingredient, :amount, :at, :packages, :sample)

  class Delivery
    def initialize(id:, ingredient:, amount:, at:, packages: nil, sample: nil) = super
  end
end
