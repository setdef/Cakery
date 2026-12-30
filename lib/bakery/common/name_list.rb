# frozen_string_literal: true

require_relative "../allergens"

module Bakery
  # Names that somebody chooses some of, such as the flavors of a cake, by typing them or
  # from a list.
  class NameList
    # What somebody can be allergic to, where any word counts that nobody has written before.
    # `known` is a KnowAllergens.
    def self.allergens(known) = new(-> { known.all }) { |text, all| Allergens.read(text, all) }
    # The flavors that the bakery bakes, and those that the block says a cake has already.
    # `flavors` is the repository of these.
    def self.flavors(flavors, &chosen) = new(-> { flavors.all.map(&:name) | chosen.call }) { |text, all| all.select { |name| name.casecmp?(text.strip) } }

    # `all` gives every name, and the block the names in a text that somebody typed.
    def initialize(all, &read)
      @all = all
      @read = read
    end

    def all = @all.call
    def read(*texts) = texts.flat_map { |text| @read.call(text, all) }.uniq
    # The first text that has none of the names, or nil.
    def strange(*texts) = texts.find { |text| !text.strip.empty? && @read.call(text, all).empty? }
    # The names that begin as somebody typed.
    def completing(text) = all.select { |name| name.downcase.start_with?(text.strip.downcase) }
    # The names once somebody chose one, or let go of it.
    def toggle(names, name) = names.include?(name) ? names - [name] : names + [name]
  end
end
