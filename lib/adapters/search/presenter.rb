# frozen_string_literal: true

require_relative "../common/view_models"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::SystemSearch, what the system's search finds of the bakery on this device.
    class SearchPresenter
      ABOUT = "The search of this device then finds your orders, customers, and showpieces, and the pages of Cakery Help. A result can have a customer’s name, and never their number, their allergies, or money. The sample orders are never there."
      WHY_NOT = "This copy of Cakery can’t show anything in the search of this device. Ask whoever set it up for one that can. The search in Cakery finds all of it."

      def initialize(shown)
        @shown = shown
        shown.title = "Show in Search"
        shown.about = ABOUT
      end

      def search(possible:, on:)
        @shown.possible = possible
        @shown.on = on
        @shown.why_not = possible ? nil : WHY_NOT
      end

      def not_here(several)
        @shown.not_here = ViewModels::Notice.new("That Isn’t Here", "It isn’t in the bakery that is open.#{' Go to another of your bakeries, and choose it again in the search.' if several}")
      end

      def went_on(took)
        @shown.went_on = took
      end
    end
  end
end
