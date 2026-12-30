# frozen_string_literal: true

require_relative "change"

module Bakery
  # Takes what is personal out of changes, for a customer who asks the bakery to forget
  # them. What stays of an order is what the bakery's money and flour went into.
  class Forgetting
    # What stays of a thing of any kind, also of one that only a later version of the app knows.
    # `kept` has the names of the fields beside these that say nothing of anybody, from a version that knows.
    ALWAYS = %w[forgotten here photos_gone kept].freeze
    CAKE = %w[sizes shape recipes icing font piping].freeze
    # What stays beside that. Every other field goes, also one that a later version added. This version
    # forgets customers and orders, and a later one can forget whatever it has words in.
    IMPERSONAL = {
      "order" => [*CAKE, "sample", "number", "customer", "pickup", "rush", "discount", "prices", "work", "fee"],
      "idea" => [*CAKE, "sample"],
      "payment" => %w[order cents at],
      "delivery" => %w[ingredient amount at packages sample]
    }.freeze

    # What this version knows to say something of somebody. It goes, whatever `kept` has.
    PERSONAL = { "customer" => %w[name phone allergies], "order" => %w[message lettering notes photo allergies allergy_free settled], "idea" => %w[name message lettering] }.freeze

    # Whether a field of a kind of thing says nothing of anybody, as far as this version knows, or by the
    # names that the thing has `kept`.
    def self.impersonal?(kind, field, kept = [])
      ALWAYS.include?(field) || IMPERSONAL.fetch(kind, ALWAYS).include?(field) || (kept.include?(field) && !PERSONAL.fetch(kind, []).include?(field))
    end

    # The names in the field `kept`, which can come from anybody.
    def self.names(kept) = kept.is_a?(Array) ? kept.grep(String) : []

    # What forgets things, to write into the book. `things` has the kinds and the ids, and
    # `photos` the names of those that go, by the orders that ever had them. `kept` has names for that
    # field which the facts lack. A customer isn't there afterwards, and an order is.
    def self.of(facts, things, photos = {}, kept = {})
      things.to_h do |key|
        names = names(facts[key]["kept"]) | kept.fetch(key, [])
        personal = facts[key].keys.reject { |field| impersonal?(key.first, field, names) }.to_h { |field| [field, nil] } #: Hash[String, untyped]
        personal["here"] = nil if key.first == "customer"
        gone = photos.slice(key).to_h { |_, some| ["photos_gone", some] }
        [key, { "forgotten" => true, **personal, **gone, **(names.empty? ? {} : { "kept" => names }) }]
      end
    end

    # What each change forgets, by the kind and the id of each thing, with the names that it has `kept`.
    def self.in(*changes)
      changes.flat_map { |change| change.writes.select { |_, fields| fields["forgotten"]&.value }.map { |key, fields| [key, names(fields["kept"]&.value)] } }
    end

    # `things` are as `in` gives them. One can be there several times.
    def initialize(things)
      @things = {}
      things.each { |key, kept| @things[key] = [*@things[key], *kept] }
    end

    def call(change)
      return change unless change.writes.any? { |key, _| @things[key] }

      change.with(writes: change.writes.to_h { |key, fields| [key, @things[key] ? blank(key, fields) : fields] })
    end

    private

    def blank(key, fields)
      kept = @things.fetch(key) + Forgetting.names(fields["kept"]&.value)
      fields.to_h { |field, write| [field, Forgetting.impersonal?(key.first, field, kept) ? write : Write.new(nil, write.over)] }
    end
  end
end
