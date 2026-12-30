# frozen_string_literal: true

require_relative "../../bakery/pantry/output"
require_relative "../words"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::ShelfForm, what somebody fills in for a shelf.
    class ShelfEntryPresenter
      # What can have happened to a shelf, and what the button says that writes it down.
      WAYS = { came_in: ["Came In", "Put on Shelf"], counted: ["Counted", "Keep Count"], lost: ["Lost", "Take Off Shelf"] }.freeze

      def initialize(shown) = @shown = shown

      # An Output::ShelfEntry.
      def entry(entry)
        @shown.title = entry.name
        @shown.ways = WAYS.values.map(&:first)
        @shown.way = WAYS.keys.index(entry.way) || 0
        @shown.fields = fields(entry)
        @shown.summary = summary(entry)
        @shown.done = WAYS.fetch(entry.way).last
        @shown.complete = entry.complete
        @shown.begun = entry.begun
      end

      private

      def fields(entry)
        packages = entry.packages.map { |package| ViewModels::ShelfField.new("#{package.several.capitalize} of #{Words.amount(package.holds, entry.unit)}", true, nil) }
        [*packages, ViewModels::ShelfField.new([packages.empty? ? "Amount" : "Loose", entry.unit].reject(&:empty?).join(", in "), false, entry.unit)]
      end

      def summary(entry)
        return "“#{entry.unread}” isn’t a number." if entry.unread

        before = Words.amount(entry.before, entry.unit)
        return "On the shelf: #{before}" unless entry.begun

        entry.after.negative? ? "The shelf has only #{before}. Count it first." : "On the shelf: #{before} now, #{Words.amount(entry.after, entry.unit)} after this"
      end
    end
  end
end
