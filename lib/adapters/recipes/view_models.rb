# frozen_string_literal: true

module Bakery
  module ViewModels
    # A flavor in a list, with what somebody can be allergic to in it, and what a tier takes.
    class FlavorRow < Data.define(:id, :name, :contains, :takes)
    end

    # A form for a flavor: whether it is `new`, its title, what the button says that writes it down, what is in it, as texts, with the names of
    # what somebody wrote down that it contains, and a RecipeLine for each ingredient, what will be new in the pantry, what the ingredients
    # bring along, in words and by name, the names of all ingredients that there are, and why it can't be written down yet, or nil. `refusal` is
    # why the line that somebody added last is no good, or nil, and `written` the id of the flavor once it is written down.
    class RecipeForm < Struct.new(:new, :title, :done, :name, :inches, :contains, :steps, :lines, :news, :known_contents, :brought, :ingredients, :trouble, :refusal, :written)
    end

    # A line of it, with the text for the amount, the unit that this counts, and whether the ingredient is `fresh`, so that the pantry has yet to
    # learn its unit.
    class RecipeLine < Data.define(:name, :amount, :unit, :fresh)
    end

    # What the bakery bakes: a FlavorRow for each flavor, the About of the selected one, or nil, and what to say in the place of none, or nil.
    # A flavor can be added while the list is `addable`,
    # and the selected one changed or taken away while it is `changeable` or `droppable`.
    class RecipesList < Struct.new(:flavors, :card, :nothing, :addable, :changeable, :droppable)
    end
  end
end
