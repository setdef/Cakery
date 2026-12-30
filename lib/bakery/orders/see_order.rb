# frozen_string_literal: true

require_relative "telling_orders"

module Bakery
  # Somebody has an order before them, in a list or alone, and looks how it stands and what they can do with it.
  class SeeOrder
    # `edit` is a LookUpOrder, or a DraftOrder until somebody takes the order, and `answers` an AnswerForCake. `output` answers _OrderOutput.
    def initialize(edit, answers, output)
      @edit = edit
      @answers = answers
      @output = output
    end

    # A list asks this of each of its rows, so it has nothing that takes a while to find out.
    def look = @output.order(TellingOrders.now(@edit, @answers))
  end
end
