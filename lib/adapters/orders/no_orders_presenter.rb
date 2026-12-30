# frozen_string_literal: true

require_relative "../../bakery/orders/output"
require_relative "../common/nothing_presenter"

module Bakery
  module Presenters
    # Presents that there are no orders where somebody looks for some.
    class NoOrdersPresenter
      # What a part of the book says when it is empty.
      EMPTY = { "Today" => "Nobody Picks Up a Cake Today", "This Week" => "Nobody Picks Up a Cake This Week", "Unpaid" => "Everything Is Paid", "All Orders" => "No Orders", "Canceled" => "Nobody Has Canceled" }.freeze

      # What to do first in an empty bakery, or why nothing is found, in an Output::OrderBook or an Output::OrderSearch.
      def nothing(found)
        return NothingPresenter.yet(may_change: found.may_change, coming: found.coming) if found.unopened
        return NothingPresenter.of("No Orders Found", "Nothing here fits what you look for.", acts: %i[end_search]) if found.searching

        NothingPresenter.of(EMPTY.fetch(found.part), coming: found.coming)
      end

      # What somebody can type to find an order.
      def hint = "Customer, message, flavor, or number"
    end
  end
end
