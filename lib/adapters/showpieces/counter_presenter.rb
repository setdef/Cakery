# frozen_string_literal: true

require_relative "../cakes/view_models"

module Bakery
  module Presenters
    # Presents the counter of the bakery, which a cake on show stands on: a wall of tiles behind it, a
    # top of warm wood, and the front of the counter. The colors are muted, and light or dark, so that
    # the cake is what somebody looks at.
    class CounterPresenter
      Paint = ViewModels::Paint

      # The color of each part.
      class Shades < Data.define(:wall, :grout, :top, :grain, :lip, :front)
      end

      LIGHT = Shades.new(wall: Paint.new(0.68, 0.77, 0.73), grout: Paint.new(0.8, 0.86, 0.82), top: Paint.new(0.72, 0.52, 0.34), grain: Paint.new(0.64, 0.44, 0.27), lip: Paint.new(0.84, 0.66, 0.46), front: Paint.new(0.53, 0.36, 0.23))
      DARK = Shades.new(wall: Paint.new(0.1, 0.17, 0.16), grout: Paint.new(0.16, 0.24, 0.22), top: Paint.new(0.3, 0.2, 0.13), grain: Paint.new(0.25, 0.16, 0.1), lip: Paint.new(0.4, 0.28, 0.19), front: Paint.new(0.19, 0.12, 0.08))
      # How deep the top looks, as a part of the height.
      DEPTH = 0.07
      # How high the lip of the top is, in points, and how thick a line of the wood.
      LIP = 3
      LINE = 1.5
      # How wide and high a tile is, and the joint between two, in points.
      ACROSS = 72
      HIGH = 36
      JOINT = 2
      # Where each line of the wood begins, how it bends, and where it ends: how far along and how deep,
      # as parts of the width and of the depth of the top.
      GRAIN = [
        [[0.0, 0.3], [0.2, 0.15], [0.3, 0.45], [0.55, 0.3]],
        [[0.2, 0.75], [0.4, 0.6], [0.6, 0.9], [0.85, 0.7]],
        [[0.5, 0.15], [0.7, 0.3], [0.8, 0.05], [1.0, 0.2]],
        [[0.0, 0.9], [0.1, 0.8], [0.15, 0.95], [0.25, 0.85]]
      ].freeze

      # How far above the foot of a picture a cake on the counter stands.
      def above = 40

      # The counter as a Picture that fills the width and the height, and that nobody can change. A
      # cake's stand is on it at `base` from the top.
      def present(width, height, base, dark:)
        shades = dark ? DARK : LIGHT
        # At whole points, or each part would cover only a half of the row where it meets the next.
        wide = width.ceil
        high = height.ceil
        deep = (high * DEPTH).round
        back = base.round - deep
        front = base.round + (deep / 2)
        Ractor.make_shareable(ViewModels::Picture.new([
          *wall(wide, back, shades), band(wide, back, front, shades.top), *grain(wide, back, front, shades.grain),
          band(wide, front, high, shades.front), band(wide, front, front + LIP, shades.lip)
        ]))
      end

      private

      # Tiles, each row half a tile along from the row above, up from the counter.
      def wall(wide, back, shades) = [band(wide, 0, back, shades.wall), *Array.new(back.fdiv(HIGH).ceil) { |row| joints(wide, back, row, shades.grout) }.flatten]

      # What is between a row of tiles and the one above, and between its tiles.
      def joints(wide, back, row, grout)
        under = back - ((row + 1) * HIGH)
        top = under.clamp(0, back)
        start = row.odd? ? ACROSS / 2 : 0
        beside = Array.new(((wide - start) / ACROSS) + 1) { |tile| rectangle(start + (tile * ACROSS), top, JOINT, (under + HIGH - top).clamp(0, HIGH), grout) }
        [band(wide, top, (under + JOINT).clamp(0, back), grout), *beside]
      end

      def grain(wide, back, front, paint)
        GRAIN.map do |from, bend, other_bend, to|
          ViewModels::Curve.new(on_top(from, wide, back, front), on_top(bend, wide, back, front), on_top(other_bend, wide, back, front), on_top(to, wide, back, front), LINE, paint)
        end
      end

      def on_top(point, wide, back, front) = [point[0] * wide, back + (point[1] * (front - back))]

      def band(wide, from, to, paint) = rectangle(0, from, wide, to - from, paint)
      def rectangle(left, top, width, height, paint) = ViewModels::Rectangle.new(left.to_f, top.to_f, width.to_f, height.to_f, paint)
    end
  end
end
