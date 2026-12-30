# frozen_string_literal: true

require "json"
require_relative "change"

module Bakery
  # All that the bakery knows, from the changes that were made, each taken in once and in
  # whatever order they come. This is how the changes of two devices merge.
  #
  # A field has the value that nobody has replaced. Two devices that change it without
  # knowing of each other leave two such values. The one that is later by the clock counts,
  # and the other stays in `others` until somebody writes the field again. So a clock that
  # is wrong decides only between changes made apart, and never against a later one.
  #
  # Every device writes what a bakery begins with, whenever it is set up. That never counts
  # against what somebody entered, and isn't in `others` then.
  class Facts
    # Which change wrote a value, when, whether that was only what every bakery begins with, and
    # who did it, as Change#by has it.
    Writer = Data.define(:id, :at, :beginning, :by)
    # A value that nobody has replaced.
    Standing = Data.define(:writer, :value)
    # What a Checkpoint has of who wrote each field of some things of a kind, which `writers` reads.
    Unread = Data.define(:kind, :things, :writers)
    # So many things are searched at once.
    SLICE = 500
    NOTHING = {} #: Hash[String, untyped]
    NOTHING.freeze

    def initialize
      @things = Hash.new { |kinds, kind| kinds[kind] = {} }
      # Who wrote each field's value, by the kind and the id of the thing. The values beside it
      # are rare, and apart.
      @writers = Hash.new { |kinds, kind| kinds[kind] = {} }
      @unread = []
      @others = {}
      # The ids of changes that others replaced before they came.
      @awaited = {}
      @people = {}
    end

    # The ids of whoever did something here, other than the owner.
    def people = @people.keys

    # Takes a change in, and returns the kind and the id of each thing that it wrote to.
    def take(change)
      writer = Writer.new(change.id, change.at, change.beginning?, change.by)
      @people[change.by] = true if change.by
      change.writes.each do |key, fields|
        writers = writers(key)
        thing = thing(key)
        fields.each do |field, write|
          next settle(key, field, Standing.new(writer, write.value), write.over) unless follows?(writers[field], write, key, field)

          thing[field] = write.value
          writers[field] = writer
        end
      end
      change.writes.keys
    end

    # The fields of a thing, by its kind and its id. It has none until a change writes one.
    def [](key) = @things[key.first][key.last] || NOTHING
    # The fields of each thing of a kind, by its id.
    def all(kind) = @things[kind]

    # The kinds of things that there are.
    def kinds = @things.keys

    # Which of some names of photos are anywhere in the fields of a thing that nobody has forgotten. With
    # years of orders, a search of their JSON takes less than half as long as looking at each value.
    def having(names)
      name = /"(#{Regexp.union(names)})"/
      @things.each_value.flat_map { |things| things.each_value.each_slice(SLICE).flat_map { |some| JSON.generate(some.reject { |fields| fields["forgotten"] }).scan(name).flatten } }.uniq
    end

    # What a field has in each thing that has one, of whatever kind.
    def values(field) = @things.each_value.flat_map { |things| things.each_value.filter_map { |fields| fields[field] } }

    # The ids of the changes that a write to a field replaces.
    def over(key, field) = standing(key, field).map { |one| one.writer.id }

    # The values of a field that were written apart from the one that counts, and differ from it.
    def others(key, field) = apart(key, field).map(&:value)
    # The same, each with its Writer.
    def apart(key, field) = @others.fetch([key, field], NONE).uniq(&:value).reject { |one| one.value == self[key][field] }
    # Who wrote the value of a field, as Change#by has it.
    def by(key, field) = writer(key, field)&.by

    # The Facts of only these things, to try changes on. The ones here stay as they are.
    def only(keys) = Facts.new.tap { |facts| facts.fill_in(keys.to_h { |key| [key, [self[key], writers_of(key)]] }, @others, @awaited) }

    # All of it for a Checkpoint: blocks that each give a piece that JSON can have. The first of each
    # pair has some things of one kind, so many at most, and the second who wrote what these have. The
    # last block is alone, and has what was written apart and who was here.
    def pieces(size)
      things = @things.flat_map do |kind, all|
        all.keys.each_slice(size).flat_map { |ids| [-> { [kind, all.slice(*ids)] }, -> { ids.map { |id| pack([kind, id]) } }] }
      end
      [*things, -> { [@others.map { |place, some| [place, some.map { |one| [one.writer.to_h.values, one.value] }] }, @awaited.to_a, people] }]
    end

    # The Facts of such pieces, again as blocks. The one with who wrote some things is called once
    # somebody writes to one of them, or asks. When it makes no sense, `again` gives the same Facts in
    # another way, as they were then.
    def self.from(pieces, &again) = new.tap { |facts| facts.fill(pieces, again) }

    # The Facts of some changes.
    def self.of(changes) = new.tap { |facts| changes.each { |change| facts.take(change) } }

    def fill(pieces, again = nil)
      @again = again
      *things, _rest = pieces
      others, awaited, people = pieces.fetch(-1).call
      things.each_slice(2) do |pair|
        some, writers = pair #: [^() -> untyped, ^() -> untyped]
        kind, fields = some.call
        @things[kind].merge!(fields)
        @unread << Unread.new(kind, fields, writers)
      end
      @others = others.to_h { |place, some| [place, some.map { |parts, value| Standing.new(written_by(parts), value) }] }
      @awaited = awaited.to_h
      @people = people.to_h { |id| [id, true] }
    end

    protected

    # Takes some things over from other Facts, each with its fields and who wrote them.
    def fill_in(things, others, awaited)
      things.each do |(kind, id), (fields, writers)|
        next if fields.empty? && writers.empty?

        @things[kind][id] = fields.dup
        @writers[kind][id] = writers.dup
      end
      @others, @awaited = [others, awaited].map { |places| places.select { |(key, _), _| things.key?(key) } }
    end

    # The parts of each Writer of a thing, and which of them wrote each of its fields, in the
    # order of those.
    def pack(key)
      some = written(key) || {}
      return some if some.is_a?(Array)

      all = some.values.compact.uniq(&:id)
      places = all.each_with_index.to_h { |writer, place| [writer.id, place] }
      [all.map { |writer| writer.to_h.values }, self[key].keys.map { |field| some[field]&.then { |writer| places.fetch(writer.id) } }]
    end

    private

    NONE = [] #: Array[Standing]
    NONE.freeze
    private_constant :NONE

    # Whether a write knows of all that was written to the field before, as nearly each does.
    def follows?(writer, write, key, field)
      over = write.over
      return false unless writer ? over.size == 1 && over.first == writer.id : over.empty?

      (@others.empty? || !@others.key?([key, field])) && (@awaited.empty? || !@awaited.key?([key, field]))
    end

    # The fields of a thing, to change. Those from a Checkpoint are frozen.
    def thing(key)
      kind, id = key
      thing = (@things[kind][id] ||= {})
      thing.frozen? ? @things[kind][id] = thing.dup : thing
    end

    # The same as `writers`, and nothing is noted of a thing that nobody wrote.
    def writers_of(key) = written(key) ? writers(key) : NOTHING

    def writer(key, field) = written(key)&.then { writers(key)[field] }

    # The Writer of each field of a thing. Those from a Checkpoint are packed until somebody asks,
    # since most things of years ago never change again.
    def writers(key)
      kind, id = key
      some = written(key) || @writers[kind][id] = {}
      some.is_a?(Array) ? @writers[kind][id] = unpack(some, self[key]) : some
    end

    # The same as it is here, packed or not, or nil for a thing that nobody wrote.
    def written(key)
      kind, id = key
      @writers[kind][id] || (read_writers(key) && @writers[kind][id])
    end

    # Reads those of a thing and of its neighbors, if they are still unread. Returns whether they were.
    def read_writers(key)
      kind, id = key
      some = @unread.find { |one| one.kind == kind && one.things.key?(id) } or return false
      packed = packed_in(some)
      @unread.delete(some)
      @writers[kind].merge!(some.things.keys.zip(packed).to_h) { |_, now, _| now }
      true
    end

    # Who wrote each thing of an Unread, packed. Nobody has written to any of them since the Checkpoint
    # was made, so another reading of the changes before it says the same.
    def packed_in(some)
      packed = NoSense.guard(&some.writers)
      raise NoSense unless packed.is_a?(Array) && packed.size == some.things.size && some.things.each_value.with_index.all? { |fields, at| packed?(packed[at], fields) }

      packed
    rescue NoSense
      whole = @whole || @again&.call or raise
      @whole = whole
      some.things.keys.map { |id| whole.pack([some.kind, id]) }
    end

    # Whether something is what `pack` makes for a thing of these fields.
    def packed?(one, fields)
      parts, places = one if one.is_a?(Array)
      parts.is_a?(Array) && places.is_a?(Array) && places.size == fields.size && places.all? { |place| place.nil? || (place.is_a?(Integer) && parts[place].is_a?(Array)) }
    end

    def unpack(packed, fields)
      parts, places = packed
      all = parts.map { |some| written_by(some) }
      fields.keys.zip(places).to_h { |field, place| [field, place && all.fetch(place)] }
    end

    def written_by(parts) = parts.then { |id, at, beginning, by| Writer.new(id, at, beginning, by) }

    def standing(key, field)
      writer = writer(key, field) or return NONE
      [Standing.new(writer, self[key][field]), *@others.fetch([key, field], NONE)]
    end

    # Puts a write among those that stand, without the ones that it replaces.
    def settle(key, field, written, over)
      place = [key, field] #: [thing, String]
      before = standing(key, field)
      awaited = @awaited.fetch(place, []) + (over - before.map { |one| one.writer.id })
      left = [*before, written].reject { |one| (over + awaited).include?(one.writer.id) }
      entered = left.reject { |one| one.writer.beginning }
      left = entered if entered.any?
      @awaited[place] = awaited - [written.writer.id]
      first, *others = left.sort_by { |one| [-one.writer.at, one.writer.id] }
      thing(key)[field] = first&.value
      writers(key)[field] = first&.writer
      others.empty? ? @others.delete(place) : @others[place] = others
    end
  end
end
