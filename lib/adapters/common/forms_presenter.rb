# frozen_string_literal: true

require_relative "troubles_presenter"

module Bakery
  module Presenters
    # Presents the names on a form: what it is called, what the button says that writes it down, and what to ask
    # somebody who would lose something with it, with the button that says so.
    class FormsPresenter < TroublesPresenter
      # By what a form is for, the title and the button, each for a new one and for one that there is.
      TITLES = {
        flavor: [["New Flavor", "Add Flavor"], ["Edit Flavor", "Save"]], ingredient: [["New Ingredient", "Add to Pantry"], ["Edit Ingredient", "Save"]],
        showpiece: [["New Showpiece", "Add Showpiece"], ["Edit Showpiece", "Save"]], order: [["New Order", ""], ["Edit Order", ""]], customer: [["Edit Customer", ""], ["Edit Customer", ""]]
      }.freeze
      # What to ask about losing a new one, and the button.
      LOSING = { showpiece: ["Discard this showpiece?", "Discard Showpiece"], order: ["Discard this order?", "Discard Order"] }.freeze
      CHANGES = ["Discard your changes?", "Discard Changes"].freeze

      def title(kind, new) = TITLES.fetch(kind).fetch(new ? 0 : 1).first
      def done(kind, new) = TITLES.fetch(kind).fetch(new ? 0 : 1).last
      def question(kind, new) = losing(kind, new).first
      def discard(kind, new) = losing(kind, new).last

      private

      def losing(kind, new) = new ? LOSING.fetch(kind, CHANGES) : CHANGES
    end
  end
end
