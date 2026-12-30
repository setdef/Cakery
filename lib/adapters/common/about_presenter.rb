# frozen_string_literal: true

require_relative "../words"
require_relative "view_models"

module Bakery
  module Presenters
    # Presents what somebody asks of the thing that is selected in a list. What is empty isn't in it.
    class AboutPresenter
      # What is known of a thing, with nothing of it that is empty.
      def about(title, note, facts, lists) = ViewModels::About.new(title:, note:, facts: Words.filled(facts), lists: Words.filled(lists))
    end
  end
end
