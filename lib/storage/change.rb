# frozen_string_literal: true

module Bakery
  # What a change wrote into a field, and the ids of the changes whose values it replaced. It
  # is a Struct, since years of changes have hundreds of thousands of them, and Ruby makes one
  # in a third of the time that a Data takes.
  Write = Struct.new(:value, :over)

  # Something that somebody did, as the bakery keeps it: an id, the time by the clock of
  # the device, what they would call it, and what it wrote. `writes` has, for the kind and
  # the id of each thing, a Write for each field. All of a change happens, or nothing. `by`
  # is the id of the person who did it, or nil when that was the bakery's owner.
  # `more` is what a later version of the app added, which this one passes on.
  Change = Data.define(:id, :at, :act, :writes, :by, :more)

  class Change
    # What SetUpShop calls the change that puts in what every bakery begins with.
    BEGINNING = "Open the Bakery"

    # Whether nobody entered what it wrote.
    def beginning? = act == BEGINNING

    NOTHING = [] #: Array[String]
    NOTHING.freeze
    private_constant :NOTHING

    def initialize(id:, at:, act:, writes:, by: nil, more: {}) = super

    # The change as JSON can have it, and back.
    def to_json_hash
      set = writes.map { |(kind, thing), fields| [kind, thing, fields.transform_values { |write| write.over.empty? ? [write.value] : [write.value, write.over] }] }
      { "id" => id, "at" => at, "act" => act, "set" => set, **(by ? { "by" => by } : {}), **more }
    end

    def self.from(hash)
      writes = hash.fetch("set").to_h { |kind, thing, fields| [[kind, thing], fields.transform_values { |value, over| Write.new(value, over || NOTHING) }] }
      new(id: hash.fetch("id"), at: hash.fetch("at"), act: hash.fetch("act"), writes:, by: hash["by"]&.then { |by| -by }, more: hash.except("id", "at", "act", "set", "by"))
    end
  end
end
