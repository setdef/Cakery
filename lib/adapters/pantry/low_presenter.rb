# frozen_string_literal: true

require_relative "../../bakery/pantry/output"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::LowShelves, for a screen that has no more room for the pantry.
    class LowShelvesPresenter
      def initialize(shown) = @shown = shown

      # An Output::Pantry.
      def pantry(pantry)
        @shown.count = pantry.low
        @shown.words = "#{pantry.low} running low"
      end
    end
  end
end
