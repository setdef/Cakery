# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "step"

Step.framework("CoreGraphics")

module Bakery
  # Paints a Picture of the view models with Core Graphics, in a context whose y axis points down, as
  # in a UIView and in a flipped NSView.
  class Painter
    def self.paint(context, picture) = new(context).paint(picture)

    def initialize(context)
      @context = context
      layers = {} #: Hash[ViewModels::Picture, untyped]
      @layers = layers.compare_by_identity
    end

    def paint(picture)
      Step.cg_context_save_g_state(@context)
      picture.shapes.each { |shape| draw(shape) }
      Step.cg_context_restore_g_state(@context)
    end

    private

    # Each shape has a part that no other has.
    def draw(shape)
      case shape
      in { radius: } then block(shape)
      in { stops: } then gradient(shape)
      in { bend: } then curve(shape)
      in { heights: } then dots(shape)
      in { deep: } then garland(shape)
      in { stamp: } then stamps(shape)
      in { places: } then line(shape)
      in { x: } then disc(shape)
      in { left: } then rectangle(shape)
      end
    end

    def rectangle(shape)
      fill(shape.paint)
      Step.cg_context_fill_rect(@context, Step::CGRect[shape.left, shape.top, shape.width, shape.height])
    end

    def block(shape)
      Step.cg_context_save_g_state(@context)
      outline(shape)
      Step.cg_context_clip(@context)
      rectangle(shape)
      shape.over.each { |one| draw(one) }
      Step.cg_context_restore_g_state(@context)
    end

    # The path around a block.
    def outline(shape)
      left, top = shape.left, shape.top
      right, bottom = left + shape.width, top + shape.height
      Step.cg_context_begin_path(@context)
      Step.cg_context_move_to_point(@context, left, bottom)
      Step.cg_context_add_arc_to_point(@context, left, top, right, top, shape.radius)
      Step.cg_context_add_arc_to_point(@context, right, top, right, bottom, shape.radius)
      Step.cg_context_add_line_to_point(@context, right, bottom)
      Step.cg_context_close_path(@context)
    end

    def gradient(shape)
      colors = Step::Pointer.new(:double, count: shape.stops.size * 4)
      places = Step::Pointer.new(:double, count: shape.stops.size)
      shape.stops.each_with_index do |(place, paint), at|
        places[at] = place
        [paint.red, paint.green, paint.blue, paint.alpha].each_with_index { |amount, part| colors[(at * 4) + part] = amount }
      end
      made = Step.cg_gradient_create_with_color_components(Step.cg_color_space_create_device_rgb, colors, places, shape.stops.size)
      Step.cg_context_draw_linear_gradient(@context, made, Step::CGPoint[shape.left, shape.top], Step::CGPoint[shape.right, shape.top], 0)
    end

    def curve(shape)
      from, bend, other_bend, to = shape.from, shape.bend, shape.other_bend, shape.to
      stroke(shape.paint, shape.thickness, Step::KCGLineCapButt) do
        Step.cg_context_move_to_point(@context, from[0], from[1])
        Step.cg_context_add_curve_to_point(@context, bend[0], bend[1], other_bend[0], other_bend[1], to[0], to[1])
      end
    end

    def line(shape)
      stroke(shape.paint, shape.thickness) do
        shape.places.each_with_index { |place, at| at.zero? ? Step.cg_context_move_to_point(@context, place[0], place[1]) : Step.cg_context_add_line_to_point(@context, place[0], place[1]) }
      end
    end

    # Round dashes of no length, side by side, make a row of dots. A list shows dozens of cakes, and an
    # ellipse for each pearl takes longer. All rows are one path, since each stroke and each call costs
    # as much as many dots.
    def dots(shape)
      dash = Step::Pointer.new(:double, count: 2)
      dash[0] = 0.0
      dash[1] = shape.apart
      stroke(shape.paint, shape.across, dash:) do
        shape.heights.each do |height|
          Step.cg_context_move_to_point(@context, shape.first, height)
          Step.cg_context_add_line_to_point(@context, shape.first + ((shape.count - 0.9) * shape.apart), height)
        end
      end
    end

    def garland(shape)
      stroke(shape.paint, shape.thickness) do
        shape.count.times do |place|
          from = shape.left + (shape.wide * place)
          Step.cg_context_move_to_point(@context, from, shape.top)
          # A curve passes halfway to the point that bends it.
          Step.cg_context_add_quad_curve_to_point(@context, from + (shape.wide / 2), shape.top + (2 * shape.deep), from + shape.wide, shape.top)
        end
      end
    end

    def disc(shape)
      fill(shape.paint)
      half = shape.across / 2
      Step.cg_context_fill_ellipse_in_rect(@context, Step::CGRect[shape.x - half, shape.y - half, shape.across, shape.across])
    end

    # The stamp is painted once into a layer, and the layer onto each place.
    def stamps(shape)
      layer = @layers[shape.stamp] ||= layer(shape)
      half = shape.across / 2
      shape.places.each { |place| Step.cg_context_draw_layer_in_rect(@context, Step::CGRect[place[0] - half, place[1] - half, shape.across, shape.across], layer) }
    end

    def layer(shape)
      # A layer has a pixel for each of its points, where a screen can have three for one of the
      # context's. So it is made as large as the pixels that it covers, and drawn smaller.
      sharp = Step.cg_context_convert_size_to_device_space(@context, Step::CGSize[1, 1]).width.abs
      made = Step.cg_layer_create_with_context(@context, Step::CGSize[shape.size * sharp, shape.size * sharp], Step::NSDictionary.dictionary)
      own = Step.cg_layer_get_context(made)
      Step.cg_context_scale_ctm(own, sharp, sharp)
      Painter.paint(own, shape.stamp)
      made
    end

    def fill(paint) = Step.cg_context_set_rgb_fill_color(@context, paint.red, paint.green, paint.blue, paint.alpha)

    # Strokes the path that the block makes.
    def stroke(paint, thickness, cap = Step::KCGLineCapRound, dash: nil)
      Step.cg_context_set_rgb_stroke_color(@context, paint.red, paint.green, paint.blue, paint.alpha)
      Step.cg_context_set_line_width(@context, thickness)
      Step.cg_context_set_line_cap(@context, cap)
      Step.cg_context_set_line_dash(@context, 0.0, dash, dash ? 2 : 0)
      yield
      Step.cg_context_stroke_path(@context)
    end
  end
end
