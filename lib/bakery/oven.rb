# frozen_string_literal: true

require_relative "stage"

module Bakery
  # A part of the baking: "Preheat" to so many degrees Fahrenheit, or "Bake" or "Cool"
  # for so many minutes. A later version of the app can have other kinds, for so many minutes too, and
  # say `more` of any, which this one passes on.
  Phase = Data.define(:kind, :amount, :more)

  class Phase
    NOTHING = [] #: Array[untyped]
    NOTHING.freeze

    def initialize(kind:, amount:, more: NOTHING) = super

    # As the book has it.
    def to_field = [kind, amount, *more]
    # An oven warms by 25 degrees a minute.
    def minutes = kind == "Preheat" ? amount / 25 : amount
  end

  # A cake in the oven: its order, the phases it goes through, and for how many minutes it
  # has been there.
  Batch = Data.define(:id, :number, :phases, :minutes)

  class Batch
    def length = phases.sum(&:minutes)
    def left = [length - minutes, 0].max
    def done? = left.zero?
    # How much of it is done, from 0 to 1.
    def progress = length.zero? ? 1.0 : (minutes / length.to_f).clamp(0.0, 1.0)

    # The phase that it is in, or nil once it is done.
    def phase
      past = 0
      phases.find { |phase| (past += phase.minutes) > minutes }
    end
  end

  # How the oven is set: how many cakes have `room` in it, and the `phases` that the next one goes through.
  OvenSetting = Data.define(:room, :phases)

  class OvenSetting
    ROOM = 3
    # The parts of the baking, each with what is common. Any other number will do.
    KINDS = { "Preheat" => [325, 350, 375], "Bake" => [25, 35, 45], "Cool" => [10, 20, 30] }.freeze
    # What a cake goes through until somebody sets the oven.
    PHASES = [Phase.new("Preheat", 350), Phase.new("Bake", 35), Phase.new("Cool", 20)].freeze

    def initialize(room: ROOM, phases: PHASES) = super

    # How much there is of a part of the baking, or nil when the oven leaves it out.
    def amount(kind) = phases.find { |phase| phase.kind == kind }&.amount

    # What somebody chooses from who can't write a number: nothing, what is common, and what the
    # oven is set to.
    def offers(kind) = [nil, *[*KINDS.fetch(kind), amount(kind)].compact.uniq.sort]

    # The same with another amount of a part, or without that for nil. Whatever else a later version of the app has there stays.
    def with_amount(kind, amount)
      phase = phases.find { |one| one.kind == kind }
      earlier = KINDS.keys.take_while { |one| one != kind }
      place = phases.index(phase) || (phases.rindex { |one| earlier.include?(one.kind) } || -1) + 1
      changed = (phase || Phase.new(kind, amount)).with(amount:) if amount
      with(phases: [*phases.first(place), changed, *phases.drop(phase ? place + 1 : place)].compact)
    end
  end

  # The oven, with the cakes that are in it now. Two devices that each put one in can put
  # in more than it holds.
  Oven = Data.define(:batches, :room, :phases)

  class Oven
    # The oven as it is set, at a time. What is in it is what some orders say is baking.
    def self.at(now, setting, orders)
      baking = orders.select { |order| order.stage == Stage::BAKING }
      new(batches: baking.map { |order| Batch.new(id: order.id, number: order.number, phases: order.work.phases, minutes: order.work.minutes_in_oven(now)) }, room: setting.room, phases: setting.phases)
    end

    def full? = batches.size >= room

    # The cake of an order, by its id or its number, or nil when it isn't in the oven.
    def batch(order) = batches.find { |batch| [batch.id, batch.number].include?(order) }
  end
end
