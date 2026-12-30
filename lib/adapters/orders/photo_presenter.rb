# frozen_string_literal: true

require_relative "../common/reasons_presenter"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::Photo.
    class PhotoPresenter
      def initialize(shown) = @shown = shown

      # `trouble` is an Output::Reason, or nil.
      def photo(bytes, to_come:, coming:, trouble:)
        @shown.bytes = bytes
        @shown.to_come = to_come
        @shown.coming = coming
        @shown.trouble = trouble && "The photo couldn’t be added. #{ReasonsPresenter.new.words(trouble)}"
      end
    end
  end
end
