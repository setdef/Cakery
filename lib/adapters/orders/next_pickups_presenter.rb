# frozen_string_literal: true

require_relative "../../bakery/orders/output"
require_relative "order_rows_presenter"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::NextPickups.
    class NextPickupsPresenter
      def initialize(shown) = @shown = shown

      # Each an Output::Order.
      def next_pickups(orders)
        rows = OrderRowsPresenter.new
        @shown.lines = orders.map { |order| rows.row(order) }
      end
    end
  end
end
