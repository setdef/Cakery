# frozen_string_literal: true

require_relative "find_orders"
require_relative "output"
require_relative "../common/telling"

module Bakery
  # Somebody at the counter looks for an order, which is likely one to come.
  class SearchOrders
    # `find` is a FindOrders. `most` is how many orders to tell of at once, `coming` says whether more of the bakery is on its way from
    # another device, and `output` answers _OrderSearchOutput.
    def initialize(find, most:, coming:, output:)
      @find = find
      @most = most
      @coming = coming
      @output = output
    end

    def look
      days, count = @find.by_day(@most)
      days = days.transform_values { |some| some.map { |order| Telling.order(order) } }
      @output.search(Output::OrderSearch.new(part: @find.part, parts: @find.parts, days:, count:, most: @most, today: @find.today, completing: @find.completing,
                                             searching: @find.searching?, unopened: @find.unopened?, may_change: @find.may_change?, coming: @coming.call))
    end

    # Looks for others. `where` is as FindOrders has it.
    def look_for(**where)
      @find.look_for(**where)
      look
    end
  end
end
