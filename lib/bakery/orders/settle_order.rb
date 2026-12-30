# frozen_string_literal: true

module Bakery
  # Somebody takes money for an order, or gives it back.
  class SettleOrder
    # `edit` is an EditOrder, or a DraftOrder, and `output` answers _SettlesOrderOutput.
    def initialize(edit, output)
      @edit = edit
      @output = output
    end

    # An amount in cents, which they give `back` or take. Tells `output` whether there was one.
    def settle(cents, back:) = @output.settled(@edit.settle(cents, back:))
  end
end
