# frozen_string_literal: true

require_relative "../../bakery/customers/output"
require_relative "../orders/order_rows_presenter"
require_relative "../words"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::CustomerPage, one customer with all of their orders.
    class CustomerPagePresenter
      def initialize(shown) = @shown = shown

      # An Output::KnownCustomer, with the ids of their orders. The block gives the Output::Order at a place, once its row shows.
      def customer(known, orders, &)
        @shown.name = known.name
        @shown.facts = Words.filled({ "Phone" => known.phone, "Allergies" => Words.list(known.allergies) })
        @shown.orders = OrderRowsPresenter.new.rows(orders, &)
      end

      def gone
        @shown.name = nil
      end
    end
  end
end
