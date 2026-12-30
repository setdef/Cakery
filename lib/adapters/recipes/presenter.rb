# frozen_string_literal: true

require_relative "../../bakery/recipes/output"
require_relative "../common/about_presenter"
require_relative "../common/nothing_presenter"
require_relative "../common/view_models"
require_relative "../words"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::RecipesList, the flavors that the bakery bakes.
    class RecipesPresenter
      def initialize(shown) = @shown = shown

      # An Output::Flavors.
      def flavors(flavors)
        @shown.flavors = flavors.all.map { |one| ViewModels::FlavorRow.new(one.id, one.name, Words.contents(one.contains, one.unsaid), one.takes.map { |takes| Words.takes(takes) }.join(", ")) }
        @shown.card = flavors.selected&.then { |recipe| about(recipe) }
        @shown.nothing = (none(flavors) if flavors.all.empty?)
        @shown.addable = flavors.may_change && !(flavors.coming && flavors.all.empty?)
        @shown.changeable = flavors.may_change && !flavors.selected.nil?
        @shown.droppable = flavors.may_change && flavors.droppable
      end

      private

      def about(recipe)
        amounts = recipe.inches.empty? ? "A Tier Takes" : "A Round Tier of #{recipe.inches} Inches Takes"
        lists = { amounts => recipe.takes.map { |takes| Words.takes(takes) }, "Method" => recipe.steps.each_with_index.map { |step, index| "#{index + 1}. #{step}" } }
        AboutPresenter.new.about(recipe.name, "", { "Contains" => Words.contents(recipe.contains, recipe.unsaid) }, lists)
      end

      def none(flavors)
        NothingPresenter.of("Nothing to Bake", "Add the first flavor, with what a tier of it takes, or put back what every bakery begins with.", acts: %i[new_flavor put_back], may_change: flavors.may_change, coming: flavors.coming)
      end
    end
  end
end
