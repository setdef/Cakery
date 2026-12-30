# frozen_string_literal: true

require_relative "../../bakery/orders/output"
require_relative "../words"
require_relative "no_orders_presenter"
require_relative "order_rows_presenter"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::OrderSearch, the orders that somebody looks for in a list.
    class OrderSearchPresenter
      def initialize(shown)
        @shown = shown
        shown.hint = NoOrdersPresenter.new.hint
      end

      # An Output::OrderSearch.
      def search(search)
        rows = OrderRowsPresenter.new
        @shown.parts = search.parts
        @shown.part = search.part
        @shown.days = search.days.to_h { |date, orders| [Words.day(date, this_year: search.today.year), orders.map { |order| rows.row(order) }] }
        @shown.note = search.count ? "The first #{search.most} of #{search.count}" : ""
        @shown.completing = search.completing
        @shown.nothing = (NoOrdersPresenter.new.nothing(search) if search.days.empty?)
      end
    end
  end
end
