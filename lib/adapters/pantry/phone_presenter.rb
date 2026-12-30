# frozen_string_literal: true

require_relative "presenter"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::PantryList, the pantry of an iPhone or iPad, with a section for what runs low, and then for each place.
    class PhonePantryPresenter < PantryPresenter
      # An Output::Pantry.
      def pantry(pantry)
        @shown.shelves = pantry.shelves.map { |shelf| cell(shelf) }
        @shown.sections = pantry.places.to_h { |place, shelves| [place ? place.join(", ") : "Running Low", shelves.map { |shelf| cell(shelf) }] }
        @shown.nothing = nothing(pantry)
      end

      private

      def cell(shelf)
        amounts = [on_shelf(shelf), left(shelf)].uniq
        amounts = [amounts.first, "#{amounts.last} after the orders"] if amounts.size > 1
        ViewModels::ShelfCell.new(id: shelf.id, name: shelf.name, place: shelf.place.join(", "), amounts: amounts.join("\n"), low: shelf.low)
      end
    end
  end
end
