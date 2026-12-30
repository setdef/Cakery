# frozen_string_literal: true

require_relative "../../bakery/orders/output"
require_relative "../common/nothing_presenter"
require_relative "../words"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::DatesColumn, a place in the orders of years.
    class DatesPresenter
      NAMES = { year: "%Y", month: "%B", day: "%a %-d" }.freeze

      def initialize(shown) = @shown = shown

      # An Output::Dates.
      def dates(dates)
        @shown.lines = dates.lines.map { |one| one.is_a?(Output::DateOrder) ? order(one) : step(one) }
        @shown.nothing = (nothing(dates) if dates.lines.empty?)
      end

      private

      def order(one) = ViewModels::DateLine.new(one.step, "#{Words.time(one.pickup)}  #{one.customer}", one.step)
      def step(one) = ViewModels::DateLine.new(one.step, "#{one.date.strftime(NAMES.fetch(one.kind))}  (#{one.orders})", nil)
      def nothing(dates) = NothingPresenter.of("No Orders Yet", "Every order that you take is here by its pickup, for years.", acts: %i[new_order], may_change: dates.may_change, coming: dates.coming)
    end
  end
end
