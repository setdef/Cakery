# frozen_string_literal: true

require_relative "../../bakery/pantry/output"
require_relative "../common/forms_presenter"
require_relative "../typing/typed"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::IngredientForm, what somebody writes down of an ingredient.
    class IngredientPresenter
      NAMES = FormsPresenter.new

      def initialize(shown) = @shown = shown

      # An Output::IngredientForm.
      def ingredient(form)
        @shown.new = form.new
        @shown.title = NAMES.title(:ingredient, form.new)
        @shown.done = NAMES.done(:ingredient, form.new)
        @shown.name = form.name
        @shown.unit = form.unit
        @shown.place = form.place
        @shown.room = form.room_unread || Typed.write(form.room)
        @shown.contains = form.contains
        @shown.harmless = form.harmless
        @shown.packages = form.packages.map { |line| ViewModels::PackageLine.new(line.one, line.several, line.unread || Typed.write(line.holds)) }
        @shown.trouble = NAMES.trouble(form.trouble)
        @shown.droppable = form.droppable
      end

      # An Output::Trouble with the package that somebody added, or nil.
      def trouble(trouble)
        @shown.refusal = NAMES.trouble(trouble)
      end

      def written(id)
        @shown.written = id
      end
    end
  end
end
