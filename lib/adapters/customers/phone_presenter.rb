# frozen_string_literal: true

require_relative "presenter"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads the customers of an iPhone or iPad, a list.
    class PhoneCustomersPresenter < CustomersPresenter
      private

      def row(one) = ViewModels::CustomerCell.new(one.id, one.name, Words.join(one.phone, Words.orders(one.orders), one.allergies.join(", ")))
    end
  end
end
