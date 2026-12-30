# frozen_string_literal: true

module Bakery
  # What somebody settled about a cake that its customer may be allergic to: that `allergies` are no reason to stop, for a cake of
  # this `dough` (Cake#dough) that `contains` these. It says nothing of any other cake. The parts make sense only together, so
  # the book has them as one value.
  Settlement = Data.define(:allergies, :dough, :contains)

  class Settlement
    # One as the book has it, or nil for what this version of the app can't read, which settles nothing here.
    def self.of(field)
      return unless field.is_a?(Hash) && field.values_at("allergies", "contains").all?(Array)

      new(field["allergies"], field["dough"], field["contains"])
    end

    def self.for(allergies, cake) = new(allergies, cake.dough, cake.contains)
    def to_field = to_h.transform_keys(&:to_s)

    # Which of some allergies it settles for a cake.
    def settles(some, cake) = dough == cake.dough && (cake.contains - contains).empty? ? some & allergies : []
  end
end
