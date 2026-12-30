# frozen_string_literal: true

require_relative "../../bakery/orders/output"
require_relative "../common/view_models"
require_relative "../pantry/view_models"
require_relative "../words"
require_relative "no_orders_presenter"
require_relative "order_rows_presenter"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::OrderBook, the orders that somebody looks for in a table.
    class OrderBookPresenter
      def initialize(shown)
        @shown = shown
        shown.hint = NoOrdersPresenter.new.hint
      end

      # An Output::OrderBook. The block gives the Output::Order at a place, once its row shows.
      def book(book, &)
        @shown.parts = book.parts.transform_values { |count| ViewModels::Badge.new(count, Words.orders(count)) }
        @shown.lines = OrderRowsPresenter.new.rows(book.found, &)
        @shown.total = "#{Words.orders(book.found.size)}, #{Words.money(book.cents)}"
        @shown.sorts = book.sorts
        @shown.stages = book.stages
        @shown.nothing = (NoOrdersPresenter.new.nothing(book) if book.found.empty?)
      end
    end
  end
end
