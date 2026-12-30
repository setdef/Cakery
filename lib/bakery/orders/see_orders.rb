# frozen_string_literal: true

require_relative "find_orders"
require_relative "output"
require_relative "../common/telling"

module Bakery
  # Somebody looks at the orders that they look for, all of them in one table.
  class SeeOrders
    # `find` is a FindOrders. `coming` says whether more of the bakery is on its way from another device, and `output` answers
    # _OrderBookOutput.
    def initialize(find, coming:, output:)
      @find = find
      @coming = coming
      @output = output
    end

    # Tells `output` of them. Its block gives the Output::Order at a place, once the row shows.
    def look
      found = @find.orders
      @output.book(Output::OrderBook.new(part: @find.part, parts: @find.counts, found: found.map(&:id), cents: @find.cents, sorts: @find.sorts, stages: @find.stages,
                                         searching: @find.searching?, unopened: @find.unopened?, may_change: @find.may_change?, coming: @coming.call), &Telling.at(found))
    end

    # Each looks for others, or for the same in another order, and tells of what is there. `where` is as FindOrders has it.
    def look_for(**where)
      @find.look_for(**where)
      look
    end

    # By an Input::OrderRule, or with nil by none.
    def look_by(rule)
      @find.look_by(rule)
      look
    end

    def in_order_of(name, descending:)
      @find.in_order_of(name, descending:)
      look
    end
  end
end
