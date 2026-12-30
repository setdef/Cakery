# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "../apple/letters"
require_relative "../apple/painter"
require_relative "kit"

module Bakery
  module IOS
    LETTERS = Letters.new(C::UIFont, C::UIColor)

    # A cake with its message, wherever it shows.
    class CakeView < C::UIView
      attr_reader :cake
      # Whether something else shows the message.
      attr_accessor :wordless

      def self.for(cake)
        new.tap do |view|
          view.background_color = C::UIColor.clear_color
          view.content_mode = C::UIViewContentModeRedraw
          view.show(cake)
        end
      end

      # The cake as a picture, for a cell, a printed page, or somebody to send it to.
      def self.image(cake, size)
        C::UIGraphicsImageRenderer.alloc.init_with_size(size).image_with_actions { |_context| paint(cake, size) }
      end

      def self.paint(cake, size, drawing = DrawnCake.of(cake).fitting(size.width, size.height))
        # A view can draw before it has a size.
        return if drawing.points.zero?

        Painter.paint(C.ui_graphics_get_current_context, drawing.picture)
        letters = LETTERS.fitting(cake, drawing)
        extent = letters.size
        place = drawing.message
        letters.draw_at_point(C::CGPoint[place.left + ((place.width - extent.width) / 2), place.top + ((place.height - extent.height) / 2)])
      end

      def show(cake)
        @cake = cake
        set_needs_display
        self.is_accessibility_element = true
        self.accessibility_label = cake.words
      end

      def draw_rect(_rect)
        size = bounds.size
        wordless ? Painter.paint(C.ui_graphics_get_current_context, DrawnCake.of(cake).fitting(size.width, size.height).picture) : CakeView.paint(cake, size)
      end
    end

    # A cake on the bakery's counter, pale or dark as the screen is. The counter fills the view, and
    # the cake keeps clear of what floats over it.
    class CakeOnCounter < CakeView
      # How many points at the foot, and how many at the trailing edge, something floats over.
      attr_reader :foot, :side
      # Presents the counter.
      attr_accessor :scenery

      # `clear` is how high the room above the cake is that has nothing of it, since what goes under a
      # bar there is drawn from that room.
      def keep_clear(foot, side, clear)
        return if [foot, side, clear] == [@foot, @side, @clear]

        @foot, @side, @clear = foot, side, clear
        set_needs_display
      end

      # How far from the top the cake stands.
      def base = bounds.size.height - scenery.above - foot.to_f

      def draw_rect(_rect)
        size = bounds.size
        dark = trait_collection.user_interface_style == C::UIUserInterfaceStyleDark
        Painter.paint(C.ui_graphics_get_current_context, scenery.present(size.width, size.height, base, dark:))
        CakeView.paint(cake, size, DrawnCake.of(cake).standing(size.width - side.to_f, base, @clear.to_i))
      end
    end
  end
end
