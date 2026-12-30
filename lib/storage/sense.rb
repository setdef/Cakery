# frozen_string_literal: true

require_relative "book"
require_relative "photos"
require_relative "records"
require_relative "show_all"

module Bakery
  # Finds out which changes from another device this version of the app can make sense of, before the
  # journal has them: a bakery with one that it can't would never open again.
  class Sense
    # What a Book reads that has nothing but some facts.
    class Read
      attr_reader :known

      def initialize(facts) = @known = [facts, Known.new, []]
      def shown? = false
    end
    private_constant :Read

    # Shows all of a small or a whole bakery with these facts, as ShowAll does.
    def self.show_all(facts) = ShowAll.new(Records.new(Book.new(Read.new(facts)), photos: NoPhotos.new)).call

    # `facts` are the bakery's as they are now.
    def initialize(facts) = @facts = facts

    # Splits changes into those that make sense and the others, each in their order. A change that builds
    # on one of the others makes sense when it does so without that.
    def split(changes)
      return [changes, []] if sense?(changes)

      made = [] #: Array[Change]
      changes.partition { |change| sense?([*about_the_same(made, change), change]) && made << change }
    end

    private

    def about_the_same(changes, change) = changes.select { |one| one.writes.any? { |key, _| change.writes.key?(key) } }

    # Whether a small bakery can be shown that has only the things that these write to.
    def sense?(changes)
      facts = @facts.only(changes.flat_map { |change| change.writes.keys }.uniq)
      changes.each { |change| facts.take(change) }
      Sense.show_all(facts)
      true
    rescue StandardError
      false
    end
  end
end
