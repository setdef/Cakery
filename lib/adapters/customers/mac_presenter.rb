# frozen_string_literal: true

require_relative "presenter"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads the customers of the office, a table.
    class MacCustomersPresenter < CustomersPresenter
      private

      def row(one) = ViewModels::CustomerRow.new(one.id, one.name, one.phone, one.allergies.join(", "), one.orders.to_s, one.latest ? Words.day(one.latest) : "")
    end
  end
end
