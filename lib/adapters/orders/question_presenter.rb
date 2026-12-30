# frozen_string_literal: true

require_relative "../../bakery/orders/output"
require_relative "../words"
require_relative "cautions_presenter"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::OrderQuestion, what to ask before an order moves on.
    class OrderQuestionPresenter
      def initialize(shown)
        @shown = shown
        shown.leave = "Not Now"
      end

      # What there is to settle of a customer's allergies, each one of Output's cautions.
      def settle(customer, cautions)
        title, text, go_on = CautionsPresenter.new.question(customer, cautions)
        ask(title, text, { settled: go_on }, grave: true)
      end

      # What a customer has yet to pay, in cents.
      def collect(customer, owed) = ask("#{customer} has yet to pay #{Words.money(owed)}.", "Has the customer paid?", { paid: "Paid, Hand Over", unpaid: "Hand Over Unpaid" }, grave: false)

      def moved_on
        @shown.title = nil
      end

      private

      def ask(title, text, choices, grave:)
        @shown.title = title
        @shown.text = text
        @shown.choices = choices
        @shown.grave = grave
      end
    end
  end
end
