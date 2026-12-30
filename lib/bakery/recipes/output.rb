# frozen_string_literal: true

module Bakery
  module Output
    # A flavor: how wide the round tier is that the amounts are for, or nothing, what a tier `takes`, a Takes
    # for each ingredient, and the steps of its method.
    class Recipe < Data.define(:name, :inches, :contains, :unsaid, :takes, :steps)
    end

    # A flavor in a list, with what a tier takes, as a Recipe has that.
    class FlavorInList < Data.define(:id, :name, :contains, :unsaid, :takes)
    end

    # What a recipe brings along: the ingredients that will be `fresh` in the pantry, what somebody can be
    # allergic to in the others, and the ingredients of which nobody has said that.
    class Brought < Data.define(:fresh, :allergens, :unsaid)
    end

    # A line of a recipe, as somebody fills it in: the name of an ingredient, the amount, or nil, with the text that they typed for
    # it where that is no number, the unit, and whether the pantry has it already.
    class RecipeLine < Data.define(:name, :amount, :unit, :unread, :known)
    end

    # What somebody fills in of a flavor, as far as they got: whether it is `new`, its parts, with the text for the `inches` that
    # is no number, or nil, the RecipeLines, what the ingredients bring along, a Brought, and a Trouble that keeps it from
    # being written down, or nil. `ingredients` has the names of those that there are.
    class RecipeForm < Data.define(:new, :name, :inches, :inches_unread, :contains, :steps, :lines, :along, :ingredients, :trouble)
    end

    # How much of an ingredient a recipe takes.
    class Takes < Data.define(:name, :amount, :unit)
    end

    # What the bakery bakes: each FlavorInList, by name, the Recipe of the one that somebody selected, or nil, and whether it can be
    # `droppable`. `coming` is whether more of the bakery is on its way.
    class Flavors < Data.define(:all, :selected, :droppable, :may_change, :coming)
    end
  end
end
