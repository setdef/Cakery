# frozen_string_literal: true

require_relative "../../bakery/customers/output"
require_relative "../common/view_models"
require_relative "../words"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::Forgetting, what to ask before the bakery forgets a customer.
    class ForgettingPresenter
      ABOUT = "Their name, phone, and allergies go, and so do the messages, notes, and photos of their orders. The orders stay, for the money and the pantry. " \
              "You can’t undo this, and nothing can be undone that was done before it. Copies that you made of the bakery still have it all, wherever you put them."

      def initialize(shown)
        @shown = shown
        shown.act = "Forget Customer"
      end

      # An Output::Forgetting.
      def forgetting(told)
        pickup = told.pickup
        @shown.customer = told.customer
        @shown.possible = told.possible
        @shown.waits = pickup && ViewModels::Notice.new("#{told.name} Has a Cake to Come", "You need their name, their phone, and their allergies until the pickup, #{Words.pickup(pickup)}. Forget them once you have handed the cake over, or canceled the order.")
        @shown.question = ViewModels::Notice.new("Forget #{told.name}?", ABOUT)
      end

      def gone
        @shown.customer = @shown.waits = nil
        @shown.possible = false
      end
    end
  end
end
