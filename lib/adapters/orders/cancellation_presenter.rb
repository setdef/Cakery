# frozen_string_literal: true

require_relative "../words"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::Cancellation, what to ask before an order is canceled.
    class CancellationPresenter
      def initialize(shown)
        @shown = shown
        shown.title = "Fee for the Work"
      end

      # What the customer owes for the work, in cents.
      def cancellation(customer, fee, canceled:)
        owes = fee.zero? ? "They will owe nothing." : "They will owe #{Words.money(fee)}, since the work has begun."
        @shown.question = "Cancel the order of #{customer}? #{owes}"
        @shown.fee = fee / 100.0
        @shown.text = "What #{customer} owes for a canceled order."
        @shown.done = canceled ? "Change the Fee" : "Cancel Order"
      end
    end
  end
end
