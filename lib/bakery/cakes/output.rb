# frozen_string_literal: true

module Bakery
  module Output
    # A cake, as far as words tell it. `odd_sizes` has the sizes of its tiers as the bakery writes them, or
    # nothing where they are the usual ones, and `unsaid` the ingredients of which nobody has said what
    # is in them.
    class Cake < Data.define(:tiers, :shape, :odd_sizes, :flavors, :message, :contains, :unsaid)
    end

    # What somebody fills in of a cake: whether they may change it, its Look, how many tiers and how elaborate a piping there
    # can be, the sizes of its tiers as somebody writes them, the shapes to choose from, and what the order comes to.
    class CakeForm < Data.define(:editable, :look, :most_tiers, :sizes, :shapes, :message, :piping, :most_piping, :price)
    end

    # What it takes to find the cake of an order, and no more: what people call the order, how large the
    # cake is, as Cake has it, and its flavors.
    class ToFind < Data.define(:label, :tiers, :shape, :odd_sizes, :flavors)
    end

    # A color, by the amounts of red, green, and blue in it, each from 0 to 1, and whether light letters read
    # better on it than dark ones.
    class Tint < Data.define(:red, :green, :blue, :dark)
    end

    # Some words of a message, with a Tint of their own, or nil, and how large they are, where 1 is as large as the
    # rest of the message.
    class Piece < Data.define(:words, :tint, :size, :bold, :italic, :underline)
    end

    # What a cake looks like: how wide each tier is, from the top, whether it is `round`, so that it has no corners,
    # how elaborate the piping is, from 0 up, and the message, also in pieces.
    class Look < Data.define(:tiers, :tier_inches, :round, :shape, :flavors, :icing, :piping, :message, :font, :pieces)
    end
  end
end
