# frozen_string_literal: true

module Bakery
  module Input
    # What an ingredient comes in: a word for one, a word for several, and how much one holds: a number, or nil for none, with the text in
    # `unread` where that is no number.
    class Held < Data.define(:one, :several, :holds, :unread)
      def initialize(one: "", several: "", holds: nil, unread: nil) = super
      def blank? = one.strip.empty? && holds.nil? && unread.nil?
    end
  end
end
