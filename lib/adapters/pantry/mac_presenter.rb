# frozen_string_literal: true

require_relative "../common/view_models"
require_relative "presenter"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::PantryRoom, the pantry of the office, with a table that has a column for each amount.
    class MacPantryPresenter < PantryPresenter
      BUTTONS = { "newIngredient:" => "New Ingredient…", "countShelf:" => "Count…", "putAwayDelivery:" => "Put Away Delivery…" }.freeze
      # The commands for a selected shelf: those that change nothing, and those that do.
      LOOKING = %w[showTakers: keepTakers:].freeze
      CHANGING = %w[putAwayDelivery: countShelf: takeOffLost: editIngredient:].freeze

      def initialize(shown)
        super
        shown.title = "The Pantry"
        shown.table = "The shelves"
        shown.columns = { "ingredient" => "Ingredient", "place" => "Place", "shelf" => "On the Shelf", "left" => "After the Orders", "level" => "Level" }
        shown.buttons = BUTTONS.map { |act, title| ViewModels::Command.new(title:, act:) }
        shown.nothing_selected = "No Shelf Selected"
        shown.card_buttons = [ViewModels::Command.new(title: "Edit…", act: "editIngredient:")]
        shown.runs_low = "Running low"
        shown.on = []
      end

      # An Output::Pantry.
      def pantry(pantry)
        @shown.shelves = pantry.shelves.map { |shelf| row(shelf) }
        @shown.nothing = nothing(pantry)
        @shown.card = pantry.selected&.then { |told| about(told) }
        @shown.on = on(pantry)
      end

      private

      def on(pantry)
        on = pantry.selected ? LOOKING : [] #: Array[String]
        return on unless pantry.may_change

        on += %w[newIngredient:] unless pantry.coming && pantry.shelves.empty?
        on += CHANGING if pantry.selected
        on += %w[dropIngredient:] if pantry.droppable
        on
      end

      def row(shelf)
        ViewModels::ShelfRow.new(id: shelf.id, name: shelf.name, place: shelf.place.join(", "), on_shelf: on_shelf(shelf), left: left(shelf), low: shelf.low, level: shelf.level,
                                 low_at: shelf.low_at, nothing_at: shelf.nothing_at, fullness: "#{(shelf.level * 100).round} percent full after the orders")
      end
    end
  end
end
