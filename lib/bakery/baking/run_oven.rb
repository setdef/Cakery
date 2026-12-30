# frozen_string_literal: true

require_relative "../oven"
require_relative "../order"

module Bakery
  # Somebody looks after the oven: what bakes, what waits, and for how long the
  # next cake bakes.
  class RunOven
    # A cake in the oven, with its order.
    Baking = Data.define(:order, :batch)

    # `orders` and `settings` are the repositories, and `advance` is an AdvanceOrder. `clock` answers `now`, `permission` answers
    # `may_change?`, and `acts` has each act count as one.
    def initialize(orders:, settings:, advance:, clock:, permission:, acts:)
      @orders = orders
      @settings = settings
      @advance = advance
      @clock = clock
      @permission = permission
      @acts = acts
    end

    def may_change? = @permission.may_change?
    def now = @clock.now

    def baking
      orders = @orders.unfinished.to_h { |order| [order.id, order] }
      oven.batches.map { |batch| Baking.new(orders.fetch(batch.id), batch) }
    end

    def waiting = @orders.unfinished.select(&:waits?)
    def full? = oven.full?

    # The parts of the baking, and the amounts of one that are common.
    def kinds = OvenSetting::KINDS.keys
    def common(kind) = OvenSetting::KINDS.fetch(kind)
    # What somebody chooses from who can't write a number, and how much there is of a part of the baking, or nil when the oven
    # leaves it out.
    def offers(kind) = @settings.oven.offers(kind)
    def amount(kind) = @settings.oven.amount(kind)

    # Changes one part of the baking. With nil, the oven leaves it out. Returns whether that
    # is an amount that it can bake by.
    def set(kind, amount)
      return false unless amount.nil? || amount.positive?

      @acts.act("Change of Baking") { @settings.save_oven(@settings.oven.with_amount(kind, amount), :phases) }
      true
    end

    # The same by the place among `offers`.
    def choose(kind, place) = set(kind, offers(kind).fetch(place))

    # The ids of the orders whose cakes can go in now: those that wait, while the oven has room.
    def takes = may_change? && !full? ? waiting.map(&:id) : [] #: Array[String]
    def put_in(id) = @orders.find(id)&.then { |order| @advance.call(order) }
    # Puts the first cake that waits into the oven.
    def put_next_in = takes.first&.then { |id| put_in(id) }

    # Somebody looks whether a cake is done, which then goes on to be decorated.
    def look = @orders.look_at_the_clock

    private

    def oven = Oven.at(@clock.now, @settings.oven, @orders.unfinished)
  end
end
