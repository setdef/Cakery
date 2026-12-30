# frozen_string_literal: true

require_relative "../../bakery/orders/output"
require_relative "../words"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::Regulars, those who ordered before.
    class RegularsPresenter
      def initialize(shown) = @shown = shown

      def regulars(names)
        @shown.names = names
      end
    end

    # Loads a ViewModels::Fitting, those of them whose name has what somebody typed.
    class FittingPresenter
      def initialize(shown) = @shown = shown

      # Each an Output::Regular.
      def fitting(regulars)
        @shown.customers = regulars.map { |one| ViewModels::Regular.new(one.id, one.name, Words.join(one.name, one.phone, Words.orders(one.orders))) }
      end
    end
  end
end
