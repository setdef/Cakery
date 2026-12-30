# frozen_string_literal: true

module Bakery
  # Sums of amounts, for each of what they are for, such as the cents that were paid for each order.
  class Tally
    def initialize
      @counted = {}
      @sums = Hash.new(0)
    end

    def [](whose) = @sums[whose]
    # The ids of what is counted for something.
    def of(whose) = @counted.select { |_, (one, _)| one == whose }.keys
    # What there is something for.
    def keys = @counted.values.map(&:first).uniq

    # Counts one by its id as it is now, in the place of what it was. One that is for nothing is gone.
    def count(id, whose = nil, amount = 0)
      before, taken = @counted.delete(id)
      @sums[before] -= taken if before
      return unless whose

      @counted[id] = [whose, amount]
      @sums[whose] += amount
    end
  end
end
