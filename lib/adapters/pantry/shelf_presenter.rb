# frozen_string_literal: true

require_relative "../common/view_models"
require_relative "../orders/order_rows_presenter"
require_relative "presenter"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::ShelfPage, one shelf with the orders that take from it.
    class ShelfPresenter < PantryPresenter
      # An Output::ShelfTold.
      def shelf(told)
        @shown.name = told.shelf.name
        @shown.about = about(told)
        @shown.takers = told.takers.map { |taker| OrderRowsPresenter.new.taker(taker.order, taker.amount, told.shelf.unit) }
        @shown.nothing = (ViewModels::Nothing.new(title: "No Orders", text: "No cake that you have yet to bake takes it.") if told.takers.empty?)
      end

      def gone
        none = [] #: Array[ViewModels::TakerRow]
        @shown.name = @shown.about = @shown.nothing = nil
        @shown.takers = none
      end
    end
  end
end
