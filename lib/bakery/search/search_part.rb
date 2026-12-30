# frozen_string_literal: true

module Bakery
  # One part of what the system's search finds, such as a bakery, for KeepSearch: what it can have, and
  # which of that is yet to be looked at. It knows each thing by a key, such as "order/o12".
  #
  # `entries` has the things, as SearchEntries does: `candidates` gives the ids of all by their kind,
  # `entered?(kind, id)` says whether one can be found, and `of(kind, id)` gives its Entry, or nil.
  class SearchPart
    # The domain that its results have in the search.
    attr_reader :domain
    attr_reader :entries

    def initialize(domain, entries)
      @domain = domain
      @entries = entries
      @all = true
      @uncompared = [] #: Array[String]
      @queue = {} #: Hash[String, bool]
    end

    def look_at_all = @all = true
    def look_at(keys) = keys.each { |key| @queue[key] = true }

    # Whether all of it is to be compared with what the search has, whether that is under way, and
    # whether nothing is left to do.
    def all? = @all
    def comparing? = @uncompared.any?
    def settled? = !@all && @uncompared.empty? && @queue.empty?

    # What the search has comes first, so that what is gone goes first, and then what there is, the
    # latest first.
    def begin_to_compare(had)
      @all = false
      there = entries.candidates.flat_map { |kind, ids| ids.reverse_each.map { |id| "#{kind}/#{id}" } }
      @uncompared = [*had, *there].reverse
    end

    # The next few to compare, and the next few to look at.
    def next_to_compare(most) = @uncompared.pop(most).reverse
    def next_to_look_at(most) = @queue.each_key.first(most).each { |key| @queue.delete(key) }

    def entered?(key) = thing(key) { |kind, id| entries.entered?(kind, id) }
    def entry(key) = thing(key) { |kind, id| entries.of(kind, id) }

    private

    # Gives the block the kind and the id in a key. An id can have a slash.
    def thing(key)
      kind, id = key.split("/", 2)
      yield kind.to_s, id.to_s
    end
  end
end
