# frozen_string_literal: true

require_relative "../../bakery/recipes/output"
require_relative "../common/forms_presenter"
require_relative "../typing/typed"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::RecipeForm, what somebody writes down of a flavor.
    class RecipeFormPresenter
      NAMES = FormsPresenter.new

      def initialize(shown) = @shown = shown

      # An Output::RecipeForm.
      def recipe(form)
        @shown.new = form.new
        @shown.title = NAMES.title(:flavor, form.new)
        @shown.done = NAMES.done(:flavor, form.new)
        @shown.name = form.name
        @shown.inches = form.inches_unread || Typed.write(form.inches)
        @shown.contains = form.contains
        @shown.steps = form.steps.join("\n")
        @shown.lines = form.lines.map { |line| ViewModels::RecipeLine.new(line.name, line.unread || Typed.write(line.amount), line.unit, !line.known && !line.name.empty?) }
        @shown.ingredients = form.ingredients
        @shown.trouble = NAMES.trouble(form.trouble)
        along(form.along)
      end

      # An Output::Trouble with the line that somebody added, or nil.
      def trouble(trouble)
        @shown.refusal = NAMES.trouble(trouble)
      end

      def written(id)
        @shown.written = id
      end

      private

      # An Output::Brought.
      def along(brought)
        @shown.news = NAMES.fresh(brought)
        @shown.known_contents = NAMES.contents(brought)
        @shown.brought = brought.allergens
      end
    end
  end
end
