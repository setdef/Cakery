# frozen_string_literal: true

require_relative "../../bakery/common/output"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::Names, those that somebody chooses some of.
    class NamesPresenter
      def initialize(shown) = @shown = shown

      # An Output::Names.
      def names(names)
        @shown.all = names.all
        @shown.chosen = names.chosen
        @shown.standing = names.standing
        @shown.strange = names.strange
        @shown.completing = names.completing
      end
    end
  end
end
