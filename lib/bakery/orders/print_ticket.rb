# frozen_string_literal: true

require_relative "telling_orders"

module Bakery
  # Somebody prints or sends what the kitchen has beside the cake.
  class PrintTicket
    # `edit` is a LookUpOrder, and `output` answers _TicketOutput.
    def initialize(edit, output)
      @edit = edit
      @output = output
    end

    def look = @output.ticket(Telling.order(@edit.order), TellingOrders.facts(@edit))
  end
end
