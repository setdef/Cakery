# frozen_string_literal: true

module Bakery
  module Input
    # A line of a recipe: the name of an ingredient, how much a tier takes, a number, or nil for none, with the text in `unread` where that is no
    # number, and the unit.
    class Taken < Data.define(:name, :amount, :unit, :unread)
      def initialize(name: "", amount: nil, unit: "", unread: nil) = super
      def blank? = name.strip.empty? && amount.nil? && unread.nil?
    end
  end
end
