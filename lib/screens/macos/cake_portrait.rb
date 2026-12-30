# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    LETTERS = Letters.new(Step::NSFont, Step::NSColor)

    # A cake, as large as the view has room for, with its message.
    class CakePortrait < Step::NSView
      attr_reader :cake
      # How far above the bottom the cake stands, on a counter that another view draws, or nil.
      attr_accessor :foot

      def init_with_frame(frame)
        super
        self.accessibility_role = Step::NSAccessibilityImageRole
        self.layer_contents_redraw_policy = Step::NSViewLayerContentsRedrawDuringViewResize
        self
      end

      def cake=(cake)
        @cake = cake
        self.needs_display = true
        self.accessibility_element = !cake.nil?
        self.accessibility_label = cake&.words
      end

      def flipped? = true

      def draw_rect(_dirty)
        # A page that comes in has yet to get its size.
        return if cake.nil? || drawing.points.zero?

        Painter.paint(Step::NSGraphicsContext.current_context&.cg_context, drawing.picture)
        letters.draw_at_point(letters_origin)
      end

      private

      def drawing
        room = bounds.size
        foot ? DrawnCake.of(cake).standing(room.width, room.height - foot) : DrawnCake.of(cake).fitting(room.width, room.height)
      end

      def letters_origin
        space = drawing.message
        size = letters.size
        Step::CGPoint[space.left + ((space.width - size.width) / 2), space.top + ((space.height - size.height) / 2)]
      end

      # The message, in letters that fit the cake.
      def letters = LETTERS.fitting(cake, drawing)
    end
  end
end
