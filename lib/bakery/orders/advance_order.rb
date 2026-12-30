# frozen_string_literal: true

require_relative "../oven"
require_relative "../order"

module Bakery
  # Somebody has an order go on to its next stage.
  class AdvanceOrder
    # The first three are the repositories, and `cautions` is a Cautions. `clock` answers `now`, `permission` answers `may_change?`, and
    # `acts` has each act count as one.
    def initialize(orders:, payments:, settings:, cautions:, clock:, permission:, acts:)
      @orders = orders
      @payments = payments
      @settings = settings
      @cautions = cautions
      @clock = clock
      @permission = permission
      @acts = acts
    end

    # Why an order can't go on to its next stage, or nil when it can: :not_allowed, :canceled,
    # :handed_over, or :oven_full.
    def hindrance(order)
      return :not_allowed unless @permission.may_change?
      return :canceled if order.canceled
      return :handed_over unless order.stage.succ

      (:oven_full if order.stage == Stage::ORDERED && Oven.at(@clock.now, @settings.oven, @orders.unfinished).full?)
    end

    # What somebody has to settle before it can, as Cautions#allergies has it.
    def to_settle(order) = order.to_settle? ? @cautions.allergies(order) : [] #: Array[Output::caution]

    # `settled` is that somebody has settled what `to_settle` says, and `paid` that
    # the customer pays what is left. All of it is one act.
    def call(order, settled: false, paid: false)
      hindrance(order)&.then { |reason| raise "order #{order.label} can't go on: #{reason}" }
      raise "order #{order.label} can't go on: nobody has settled what #{order.customer.name} is allergic to" unless settled || to_settle(order).empty?

      now = @clock.now
      @acts.act(order.stage.act.to_s) do
        @orders.save((settled ? order.settle : order).go_on(@settings.oven.phases, now), :work, :settled, :allergy_free)
        @payments.save(order.payment(@payments.next_id, order.owed, now)) if paid && !order.owed.zero?
      end
    end
  end
end
