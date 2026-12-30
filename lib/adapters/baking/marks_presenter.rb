# frozen_string_literal: true

require_relative "../../bakery/baking/output"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::Marks, for a calendar.
    class MarksPresenter
      def initialize(shown) = @shown = shown

      # An Output::Marks.
      def marks(marks)
        @shown.marks = marks.full.transform_values { |full| full ? :full : :some }
        @shown.changed = marks.changed
      end
    end
  end
end
