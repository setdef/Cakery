# frozen_string_literal: true

module Bakery
  module ViewModels
    # A color, by the amounts of red, green, and blue in it, each from 0 to 1, and whether light letters read better
    # on it than dark ones.
    class Color < Data.define(:red, :green, :blue, :dark)
      def dark? = dark
    end

    # Some words of a message, with how they look beside the rest of it: a color of their own, or nil, and how large
    # they are, where 1 is as large as the rest.
    class Piece < Data.define(:words, :color, :size, :bold, :italic, :underline)
      def bold? = bold
      def italic? = italic
      def underline? = underline
    end

    # A cake to draw: how wide each tier is, from the top, whether it has no corners, its icing, how elaborate the
    # piping is, from 0 up, its message, also in pieces, and in `words`, what it looks like, for somebody who
    # can't see it.
    class Cake < Data.define(:tiers, :tier_inches, :round, :icing, :piping, :message, :font, :pieces, :words)
      def round? = round

      # A number that is the same for a cake that looks the same and is made of the same.
      def likeness = hash
    end

    # A color to paint with, by the amounts of red, green, and blue in it, and how much it covers, each
    # from 0 to 1.
    class Paint < Data.define(:red, :green, :blue, :alpha)
      def initialize(red:, green:, blue:, alpha: 1.0) = super
    end

    # All that follows is in points, from the left and from the top.

    # A part of a picture that one color fills.
    class Rectangle < Data.define(:left, :top, :width, :height, :paint)
    end

    # The same with its two upper corners round, and with shapes over it, of which only what is on it
    # shows.
    class Block < Data.define(:left, :top, :width, :height, :radius, :paint, :over)
    end

    # Light and shadow from one place across to another. Each stop is how far across, from 0 to 1, and
    # the Paint there.
    class Gradient < Data.define(:left, :right, :top, :stops)
    end

    # A line that bends: where it begins, the two places that it bends toward, and where it ends, each
    # by how far it is from the left and from the top.
    class Curve < Data.define(:from, :bend, :other_bend, :to, :thickness, :paint)
    end

    # A line from place to place, with round ends.
    class Line < Data.define(:places, :thickness, :paint)
    end

    # Rows of so many round dots, each row at one of the heights, with the middle of the first dot at
    # `first` and those of the others so far `apart`.
    class Dots < Data.define(:first, :heights, :count, :apart, :across, :paint)
    end

    # Ribbons that hang side by side, each so `wide`, and at its middle so `deep`.
    class Garland < Data.define(:left, :top, :wide, :count, :deep, :thickness, :paint)
    end

    # A round, by its middle.
    class Disc < Data.define(:x, :y, :across, :paint)
    end

    # One picture, `size` wide and high, at each of some places by its middle, `across` wide and high
    # there.
    class Stamps < Data.define(:stamp, :size, :places, :across)
    end

    # What a view paints, from the back to the front.
    class Picture < Data.define(:shapes)
    end

    # A space in a picture.
    class Space < Data.define(:left, :top, :width, :height)
    end

    # A cake as a Picture, in which an inch of cake has so many `points`: where each tier is, from the
    # top, and where the message goes. `tallest` is how high a line of the message may be.
    class CakeDrawing < Data.define(:picture, :points, :tiers, :message, :tallest)
    end

    # What somebody fills in of a cake. `look` is the Cake to draw, `sizes` a text such as "6, 9" or "9 x 13", `fonts` and
    # `shapes` what there is to choose from, and `tiers_and_price` and `piping_and_price` what the order comes to with them. The last three
    # are what somebody asked while they typed: the Cake with another message, some of its letters, each a Piece, and whether a text says
    # the sizes of the tiers.
    class CakeForm < Struct.new(:editable, :look, :tiers, :most_tiers, :tiers_and_price, :sizes, :shape, :shapes, :icing, :message, :font, :fonts, :piping, :most_piping, :piping_in_words, :piping_and_price, :saying, :letters, :sizes_fit)
    end
  end
end
