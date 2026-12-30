# frozen_string_literal: true

require_relative "../../bakery/customers/output"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::ContactQuestion, what to ask about a person of the contacts who is on the way into an order.
    class ContactPresenter
      def initialize(shown) = @shown = shown

      # An Output::ContactQuestion.
      def contact(asked)
        title, text, choices = case asked.kind
                               when :which_number then ["Which number of #{asked.name}?", "", joined(asked, ": ")]
                               when :same then ["Is this #{joined(asked, ', ').first}, who ordered before?", "", ["Yes, the Same", "Somebody Else"]]
                               when :which then ["Which #{asked.name.empty? ? 'customer' : asked.name} is this?", "", [*joined(asked, ", "), "Somebody Else"]]
                               else ["Replace what is there?", changes(asked), %w[Replace Keep]]
                               end
        @shown.title = title
        @shown.text = text
        @shown.choices = choices
      end

      # Nothing is left to ask.
      def gone
        @shown.title = nil
      end

      private

      def joined(asked, mark) = asked.choices.map { |parts| parts.reject(&:empty?).join(mark) }
      def changes(asked) = asked.changes.map { |part, there, other| "#{part == :name ? 'Name' : 'Phone'}: #{there} becomes #{other}." }.join("\n")
    end
  end
end
