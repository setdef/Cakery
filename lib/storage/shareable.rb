# frozen_string_literal: true

require_relative "change"

module Bakery
  # Takes the sample out of changes that go to another device. Give it all changes of a
  # journal, in their order: whether a payment is for an order of the sample can be in an
  # earlier one.
  #
  # A thing of the sample stays on its device whatever somebody does with it, until a change
  # takes its mark off. That change has to write all of the thing (KeepCustomers does), since
  # no other device has what it was before. One that takes the thing away with its mark, as
  # an undo does, stays here too.
  class Shareable
    def initialize = @sample = {}

    # The change without what stays here, or nil when that is all of it.
    def call(change)
      writes = change.writes.reject { |key, fields| sample?(key, fields) }
      change.with(writes:) unless writes.empty?
    end

    private

    def sample?(key, fields)
      mark = fields["sample"]
      @sample[key] = true if mark&.value
      @sample.delete(key) if mark && !mark.value && !undone?(fields)
      @sample[key] ||= true if @sample[["order", fields["order"]&.value]] && key.first == "payment"
      @sample.key?(key)
    end

    # Whether nothing is left of the thing. A customer who is forgotten is gone too, and other
    # devices have to hear of that.
    def undone?(fields) = !fields.key?("forgotten") && fields.key?("here") && !fields["here"].value
  end
end
