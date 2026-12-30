# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "step"
require_relative "drawn_cake"

module Bakery
  # Makes the letters of a cake's message, each piece in its look, for whatever draws them. A Mac and
  # an iPhone have the same names for these attributes, and another class each for a font and a color.
  class Letters
    # What the traits of a font are, which both systems have the same numbers for.
    ITALIC = 1
    BOLD = 2
    # How far letters lean, and how much thicker their strokes are in percent of their size, in a font
    # that has no italic or bold ones. Less than nothing fills them too.
    LEAN = 0.2
    THICKER = -4.0
    # The color of what has none of its own: a dark one, or white on dark icing.
    INK = [0.0, 0.0, 0.0, 0.75].freeze
    WHITE = [1.0, 1.0, 1.0, 1.0].freeze

    # `fonts` is NSFont or UIFont, and `colors` NSColor or UIColor.
    def initialize(fonts, colors)
      @fonts = fonts
      @colors = colors
    end

    # The message as large as fits its place on the CakeDrawing of a cake.
    def fitting(cake, drawing, pieces = cake.pieces) = of(cake, size(cake, drawing, pieces), pieces)

    # How many points a letter has there that is as large as the rest of the message.
    def size(cake, drawing, pieces = cake.pieces)
      line = of(cake, 100.0, pieces).size
      [DrawnCake.of(cake).letter_size(drawing, line.width / 100, line.height / 100, pieces.map(&:size).max || 1.0), 1.0].max
    end

    # The message in letters of a size.
    def of(cake, size, pieces = cake.pieces)
      pieces.each_with_object(Step::NSMutableAttributedString.new) do |piece, string|
        string.append_attributed_string(Step::NSAttributedString.alloc.init_with_string(piece.words, attributes: look(cake, piece, size)))
      end
    end

    # The same on the color of the icing, for paper or a field, where the white letters for a dark cake
    # wouldn't show.
    def on_icing(cake, size, pieces = cake.pieces) = of(cake, size, pieces).tap { |letters| put_on(letters, cake.icing) }

    # Puts the color of an icing behind letters.
    def put_on(letters, icing)
      color = @colors.color_with_red(icing.red, green: icing.green, blue: icing.blue, alpha: 1.0)
      letters.add_attribute(Step::NSBackgroundColorAttributeName, value: color, range: Step::NSRange[0, letters.length])
    end

    # The attributes of a piece, in the font of the cake or in another.
    def look(cake, piece, size, name = cake.font)
      size *= piece.size
      plain = @fonts.font_with_name(name, size:) || @fonts.system_font_of_size(size)
      bold = piece.bold? ? with(plain, BOLD) : plain
      italic = piece.italic? ? with(bold || plain, ITALIC) : bold
      attributes = { Step::NSFontAttributeName => italic || bold || plain, Step::NSForegroundColorAttributeName => color(cake, piece) } #: Hash[untyped, untyped]
      attributes[Step::NSStrokeWidthAttributeName] = THICKER unless bold
      attributes[Step::NSObliquenessAttributeName] = LEAN if piece.italic? && !italic
      attributes[Step::NSUnderlineStyleAttributeName] = Step::NSUnderlineStyleSingle if piece.underline?
      attributes
    end

    private

    # The font with another trait beside those that it has, or nil where there is no such font.
    def with(font, trait)
      made = font.font_descriptor.font_descriptor_with_symbolic_traits(font.font_descriptor.symbolic_traits | trait)
      made && @fonts.font_with_descriptor(made, size: font.point_size)
    end

    def color(cake, piece)
      own = piece.color
      red, green, blue, alpha = own ? [own.red, own.green, own.blue, 1.0] : (cake.icing.dark? ? WHITE : INK)
      @colors.color_with_red(red, green:, blue:, alpha:)
    end
  end
end
