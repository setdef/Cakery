# frozen_string_literal: true

require_relative "names_at_hand"
require_relative "../adapters/customers/controller"
require_relative "../adapters/customers/form_presenter"
require_relative "../adapters/pantry/controller"
require_relative "../adapters/pantry/form_presenter"
require_relative "../adapters/recipes/controller"
require_relative "../adapters/recipes/form_presenter"
require_relative "../adapters/showpieces/controller"
require_relative "../adapters/showpieces/form_presenter"
require_relative "../bakery/cakes/fill_in_cake"
require_relative "../bakery/common/name_list"
require_relative "../bakery/common/write_down"
require_relative "../bakery/customers/put_customer_right"
require_relative "../bakery/pantry/write_ingredient"
require_relative "../bakery/recipes/write_recipe"
require_relative "../bakery/showpieces/see_showpiece_form"

module Bakery
  # Puts together the forms for what a bakery has on cards: a customer, an ingredient, a flavor, and a cake to show. Each method gives a
  # controller, its view model, and a hash with such a pair for the names that somebody chooses there.
  class CardsAtHand
    # `records` are the Records of the bakery, `acts` has each act count as one, and `allergens` is a KnowAllergens.
    def initialize(records, acts:, allergens:)
      @records = records
      @customers = records.customers
      @ingredients = records.ingredients
      @flavors = records.flavors
      @showpieces = records.showpieces
      @acts = acts
      @allergens = allergens
    end

    # What is known of a customer, by their id, or nil once they are gone.
    def customer(id)
      customer = @customers.find(id) or return
      shown = ViewModels::CustomerForm.new
      right = PutCustomerRight.new(customer, customers: @customers, acts: @acts, output: Presenters::CustomerFormPresenter.new(shown))
      [Controllers::CustomerForm.new(right), shown, { allergies: allergens(-> { right.allergies }) { |allergies| right.change(allergies:) } }]
    end

    # An ingredient, a new one or that of an id.
    def ingredient(id)
      shown = ViewModels::IngredientForm.new
      write = WriteIngredient.new(id, ingredients: @ingredients, flavors: @flavors, acts: @acts, output: Presenters::IngredientPresenter.new(shown))
      [Controllers::IngredientForm.new(write), shown, { contains: allergens(-> { write.contains }) { |contains| write.change(contains:) } }]
    end

    # A flavor, the same way. A new one can begin with a name.
    def recipe(id, name)
      shown = ViewModels::RecipeForm.new
      write = WriteRecipe.new(id, flavors: @flavors, ingredients: @ingredients, acts: @acts, output: Presenters::RecipeFormPresenter.new(shown))
      write.name = name if name
      [Controllers::RecipeForm.new(write), shown, { contains: allergens(-> { write.contains }) { |contains| write.change(contains:) } }]
    end

    # A cake to show, the same way. A new one can begin with the cake of an order, by the id of that.
    def showpiece(id, like)
      draft = DraftShowpiece.new(id, showpieces: @showpieces, flavors: @flavors, prices: @records.settings, clock: @records.clock, acts: @acts, like: like && @records.orders.find(like)&.cake)
      fill = FillInCake.new(draft, orders: @records.orders, flavors: @flavors, showpieces: @showpieces, permission: @records.staff)
      shown = ViewModels::ShowpieceForm.new
      output = Presenters::ShowpieceFormPresenter.new(shown)
      [Controllers::ShowpieceForm.new(SeeShowpieceForm.new(fill, output), fill, draft, WriteDown.new(draft, output)), shown, { flavors: NamesAtHand.of(fill.flavors, -> { fill.chosen_flavors }) { |names| fill.set_flavors(names) } }]
    end

    private

    def allergens(chosen, &) = NamesAtHand.of(NameList.allergens(@allergens), chosen, &)
  end
end
