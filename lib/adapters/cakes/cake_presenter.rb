# frozen_string_literal: true

require_relative "view_models"

module Bakery
  module Presenters
    # Presents a cake as a drawing of it, without its message, whose letters only a system can measure.
    # The sizes here are in inches.
    class CakePresenter
      TIER_HEIGHT = 4.0
      STAND = 1.0
      # The room around the cake.
      MARGIN = 1.0
      # What shows of the tier above the one with the message, while somebody writes on it.
      ABOVE = 0.6

      # `cake` answers `tiers`, `tier_inches`, `round?`, `piping`, and `icing`.
      def initialize(cake) = @cake = cake

      # How wide and high it is with the room around it.
      def width = @cake.tier_inches.max.to_f + (2 * MARGIN)
      def height = (@cake.tiers * TIER_HEIGHT) + STAND + (2 * MARGIN)
      # How much of that shows from the bottom up while somebody writes on the lowest tier.
      def close_up = [TIER_HEIGHT + STAND + MARGIN + ABOVE, height].min

      # The CakeDrawing of the cake as large as fits a size in points.
      def fitting(wide, high) = drawing([wide / width, high / height].min, wide, high)

      # The CakeDrawing of the cake as large as fits a width, above what it stands on, `base` from the
      # top, with `clear` left empty above it.
      def standing(wide, base, clear = 0)
        points = [wide / width, (base - clear) / (height - MARGIN)].min
        drawing(points, wide, base + (MARGIN * points))
      end

      # The size of the message's letters on a CakeDrawing, for a line that is `wide` and `high` at one
      # point, and whose largest letters are `largest` times as large as the others. In a font such as
      # Zapfino, a line is more than three times as high as its size says, and may be as high as the tier.
      def letter_size(drawing, wide, high, largest = 1.0)
        room = drawing.message
        [room.width * 0.86 / [wide, 0.01].max, room.height * 0.75 / [largest, 1.0].max, drawing.tallest / [high, 0.01].max].min
      end

      private

      # The cake stands on the bottom of the size, in the middle. Where there is no room for it, an inch has no points, and the picture no
      # shapes.
      def drawing(points, wide, high)
        points = [points, 0.0].max
        bottom = high - (MARGIN * points)
        middle = wide / 2.0
        tiers = tiers(points, middle, bottom)
        ViewModels::CakeDrawing.new(picture: picture(points, middle, bottom, tiers), points:, tiers:, message: message(tiers.last, points), tallest: TIER_HEIGHT * points)
      end

      def picture(points, middle, bottom, tiers) = points.zero? ? ViewModels::Picture.new([]) : CakeShapes.new(@cake, points, middle, bottom, tiers).picture

      def tiers(points, middle, bottom)
        @cake.tier_inches.each_with_index.map do |across, index|
          inches = across.to_f
          up = STAND + (TIER_HEIGHT * (@cake.tiers - index))
          ViewModels::Space.new(left: middle - (inches * points / 2), top: bottom - (up * points), width: inches * points, height: TIER_HEIGHT * points)
        end
      end

      # The message goes on the bottom tier.
      def message(tier, points) = tier.with(top: tier.top + (0.8 * points), height: tier.height - (1.6 * points))
    end

    # The shapes that a cake is drawn with.
    class CakeShapes
      Paint = ViewModels::Paint
      # How large the parts of the piping are across, how far a swag hangs, and how wide it is. In a
      # list, an inch of cake has only a few pixels. No part reaches farther than 0.9 from an edge of
      # its tier, where the letters of a message begin.
      PEARL = 0.55
      # A swag is a ribbon, so that it can't be taken for more pearls.
      RIBBON = 0.24
      DIP = 0.76
      SWAG = 3.0
      ROSETTE = 1.1
      CROWN = 1.0
      # How round the top edge of a tier is, on a cake without corners and on one with them.
      SOFT = 0.45
      FIRM = 0.15
      PLATE = Paint.new(0.62, 0.64, 0.68)
      # The light on a round tier, from its left edge to its right.
      LIGHT = [[0.0, Paint.new(0.0, 0.0, 0.0, 0.08)], [0.2, Paint.new(1.0, 1.0, 1.0, 0.4)], [0.5, Paint.new(1.0, 1.0, 1.0, 0.0)], [0.8, Paint.new(0.0, 0.0, 0.0, 0.05)], [1.0, Paint.new(0.0, 0.0, 0.0, 0.2)]].freeze
      # What the side of a cake with corners has over its icing, and what makes a pearl shine.
      SHADE = Paint.new(0.0, 0.0, 0.0, 0.12)
      SHINE = Paint.new(1.0, 1.0, 1.0, 0.65)
      # Icing this bright, from 0 to 1, has piping in a deeper tone of it, since white wouldn't show.
      PALE = 0.85
      # What the deeper tone keeps of the icing's red, green, and blue, which makes it warmer too.
      DEEPER = [0.88, 0.7, 0.5].freeze
      CREAM = [1.0, 0.98, 0.95].freeze
      # A rosette is a swirl of cream: so many lobes around its middle, and a groove that goes so
      # many times around.
      LOBES = 8
      TURNS = 1.6
      # How much farther across a rosette's edge is than its cream.
      EDGE = 1.12
      # A part of the piping with fewer points across than this has no room for its swirl or its
      # shine. A cake in a list is so small, and is drawn with a few strokes.
      DETAIL = 9.0

      # `tiers` has the Space of each, from the top.
      def initialize(cake, points, middle, bottom, tiers)
        @cake = cake
        @points = points
        @middle = middle
        @bottom = bottom
        @tiers = tiers
      end

      def picture
        shapes = stand #: Array[shape]
        @tiers.reverse_each { |tier| shapes += [block(tier), *piping(tier)] }
        top = @tiers.first
        shapes += crown(top) if top && @cake.piping >= 5
        ViewModels::Picture.new(shapes)
      end

      private

      def stand
        width = (@cake.tier_inches.max.to_f + 1.5) * @points
        high = CakePresenter::STAND * @points
        [ViewModels::Rectangle.new(@middle - (width / 2), @bottom - high, width, high * 0.3, PLATE),
         ViewModels::Rectangle.new(@middle - @points, @bottom - (high * 0.7), 2 * @points, high * 0.7, PLATE)]
      end

      # A round tier has its light from the left. One with corners shows a side.
      def block(tier)
        over = @cake.round? ? ViewModels::Gradient.new(tier.left, tier.left + tier.width, tier.top, LIGHT) : ViewModels::Rectangle.new(tier.left + (tier.width * 0.72), tier.top, tier.width * 0.28, tier.height, SHADE)
        ViewModels::Block.new(tier.left, tier.top, tier.width, tier.height, (@cake.round? ? SOFT : FIRM) * @points, paint(icing), [over])
      end

      # What the piping of a tier has at each step, which keeps what the step before has: pearls at
      # its foot, then along its edge too, then swags that hang from the edge, then a rosette where
      # they meet. At the last step, the cake has a crown (see #crown).
      def piping(tier)
        step = @cake.piping
        return [] if step.zero?

        size = PEARL * @points
        shapes = pearls(tier, size, rows(tier, size).first(step >= 2 ? 2 : 1))
        shapes += swags(tier) if step >= 3
        shapes += rosettes(tier.left, swag_width(tier), swag_count(tier) + 1, tier.top + (0.2 * @points), ROSETTE * @points) if step >= 4
        shapes
      end

      # Where the rows of pearls are: along the foot of a tier, and along its edge.
      def rows(tier, size) = [tier.top + tier.height - (size * 0.25), tier.top + (size * 0.25)]

      # Rows of pearls whose middles are at some heights, each pearl with a shine above and left of it.
      def pearls(tier, size, heights)
        count = (tier.width / size).floor
        return [] if count.zero?

        first = tier.left + ((tier.width - ((count - 1) * size)) / 2)
        off = size * 0.14
        dots = ViewModels::Dots.new(first, heights, count, size, size, paint(cream))
        return [dots] if size < DETAIL

        [dots, ViewModels::Dots.new(first - off, heights.map { |height| height - off }, count, size, size * 0.3, SHINE)]
      end

      # Rosettes that stand side by side on the top tier.
      def crown(tier)
        size = CROWN * @points
        count = [(tier.width / size).floor, 1].max
        rosettes(tier.left + ((tier.width - ((count - 1) * size)) / 2), size, count, tier.top - (size * 0.45), size)
      end

      # How many swags hang from the edge of a tier, side by side, and how wide each is.
      def swag_count(tier) = [(tier.width / (SWAG * @points)).round, 2].max
      def swag_width(tier) = tier.width / swag_count(tier)
      def swags(tier) = [ViewModels::Garland.new(tier.left, tier.top, swag_width(tier), swag_count(tier), DIP * @points, RIBBON * @points, paint(cream))]

      # `count` rosettes side by side, `apart` from each other, at a height. One is drawn once, and put
      # onto each place, since a cake has dozens, and a list dozens of cakes.
      def rosettes(first, apart, count, y, size)
        return buds(first, apart, count, y, size) if size < DETAIL

        [ViewModels::Stamps.new(rosette, ROSETTE * @points * EDGE, Array.new(count) { |place| [first + (place * apart), y] }, size * EDGE)]
      end

      # Rosettes too small for a swirl: a round of the edge's color, one of cream, and a heart off its
      # middle, each a single stroke for all of the row.
      def buds(first, apart, count, y, size)
        off = size * 0.08
        [ViewModels::Dots.new(first, [y], count, apart, size * EDGE, paint(edge)), ViewModels::Dots.new(first, [y], count, apart, size * 0.85, paint(cream)),
         ViewModels::Dots.new(first + off, [y - off], count, apart, size * 0.3, paint(heart))]
      end

      # A swirl of cream, with an edge of the icing's color or a deeper one, which sets it off from the
      # cake and from a pale page or a dark one.
      def rosette
        @rosette ||= begin
          size = ROSETTE * @points
          middle = size * EDGE / 2
          ViewModels::Picture.new([*swirl(middle, size * EDGE, paint(edge)), *swirl(middle, size, paint(cream)), groove(middle, size)])
        end
      end

      # A round of lobes, as a star tip leaves them.
      def swirl(middle, size, paint)
        lobes = Array.new(LOBES) do |lobe|
          turn = 2 * Math::PI * lobe / LOBES
          ViewModels::Disc.new(middle + (Math.cos(turn) * size * 0.3), middle + (Math.sin(turn) * size * 0.3), size * 0.4, paint)
        end
        [*lobes, ViewModels::Disc.new(middle, middle, size * 0.72, paint)]
      end

      def groove(middle, size)
        places = (0..24).map do |step| #: [Float, Float]
          far = size * 0.34 * step / 24
          turn = 2 * Math::PI * TURNS * step / 24
          [middle + (Math.cos(turn) * far), middle + (Math.sin(turn) * far)]
        end
        ViewModels::Line.new(places, size * 0.1, paint(heart))
      end

      def edge = shaded(pale? ? deeper : icing, 0.85)
      # The color of the groove of a swirl.
      def heart = cream.zip(shaded(pale? ? deeper : icing, 0.8)).map { |amount, other| (amount + other.to_f) / 2 }
      # Cream, or on pale icing a deeper tone of it.
      def cream = pale? ? deeper : CREAM
      def shaded(color, kept) = color.map { |amount| amount * kept }
      def icing = @icing ||= [@cake.icing.red, @cake.icing.green, @cake.icing.blue].freeze
      def deeper = @deeper ||= DEEPER.each_with_index.map { |kept, part| icing.fetch(part) * kept }.freeze
      def pale? = (0.3 * icing.fetch(0)) + (0.59 * icing.fetch(1)) + (0.11 * icing.fetch(2)) > PALE
      def paint(color) = Paint.new(color.fetch(0), color.fetch(1), color.fetch(2))
    end
  end
end
