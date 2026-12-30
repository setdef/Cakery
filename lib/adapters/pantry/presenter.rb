# frozen_string_literal: true

require_relative "../../bakery/pantry/output"
require_relative "../common/nothing_presenter"
require_relative "../common/view_models"
require_relative "../words"

module Bakery
  module Presenters
    # What every app says of the pantry in the same words. `shown` is the view model that a presenter loads, and that its screen reads.
    class PantryPresenter
      def initialize(shown) = @shown = shown

      private

      # An Output::ShelfTold.
      def about(told)
        shelf = told.shelf
        facts = { "On the shelf" => on_shelf(shelf), "After the orders" => left(shelf), "Room for" => Words.amount(told.room, shelf.unit),
                  "Comes in" => told.packages.map { |package| "#{package.several} of #{Words.amount(package.holds, shelf.unit)}" }.join(", "), "Contains" => told.contains&.then { |names| Words.list(names) } || "Nobody has said yet" }
        takers = told.takers.map { |taker| "#{Words.amount(taker.amount, shelf.unit)} for #{taker.order.customer}, #{Words.day(taker.order.pickup)}" }
        ViewModels::About.new(title: shelf.name, note: shelf.place.join(", "), facts: Words.filled(facts), lists: Words.filled({ "Orders That Take It" => Words.some(takers) }))
      end

      # What to say in the place of shelves, of an Output::Pantry, or nil while there are some.
      def nothing(pantry)
        return unless pantry.shelves.empty?

        NothingPresenter.of("The Shelves Are Empty", "Add what you bake with, and what it comes in, or put back what every bakery begins with.", acts: %i[new_ingredient put_back], may_change: pantry.may_change, coming: pantry.coming)
      end

      def on_shelf(shelf) = Words.amount(shelf.on_shelf, shelf.unit)
      # What the orders leave of it.
      def left(shelf) = shelf.left.negative? ? "#{Words.amount(-shelf.left, shelf.unit)} short" : Words.amount(shelf.left, shelf.unit)
    end
  end
end
