# frozen_string_literal: true

require_relative "../order"

module Bakery
  # Somebody says of a cake in the oven that it is out, or that it needs some more minutes from now on.
  class AnswerForCake
    OUT = "out"
    ANSWERS = [OUT, "5", "10"].freeze

    # `orders` is the repository of these. `clock` answers `now`, `permission` answers `may_change?`, and `acts` has each act count as one.
    def initialize(orders:, clock:, permission:, acts:)
      @orders = orders
      @clock = clock
      @permission = permission
      @acts = acts
    end

    # Which of these somebody can say of an order's cake now, by its id. A cake can get more minutes
    # from when it goes in until somebody has said that it is out, also once the clock says that it is
    # done. Before that, it comes out as any order goes on.
    def to(id)
      order = in_oven(id) or return []
      order.stage == Stage::BAKING ? ANSWERS - [OUT] : ANSWERS
    end

    # Does what somebody said, unless that has changed meanwhile.
    def answer(id, said)
      order = in_oven(id) if ANSWERS.include?(said)
      return unless order

      act, order = said == OUT ? [Stage::BAKING.act.to_s, order.taken_out] : ["Bake Longer", order.bake_on(said.to_i, @clock.now)]
      @acts.act(act) { @orders.save(order, :work) }
    end

    private

    def in_oven(id) = (@orders.find(id) if @permission.may_change? && @orders.in_oven?(id))
  end
end
