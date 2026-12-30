# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

# The drawing of a cake, in a bitmap, with no window.
require "minitest/autorun"
require_relative "../lib/screens/apple/painter"
require_relative "../lib/adapters/cakes/cake_presenter"
require_relative "../lib/main/sample"
require_relative "nothing_unheard"

class CakePictureTest < Minitest::Test
  Presenter = Bakery::Presenters::CakePresenter

  SIDE = 220

  def cake(**parts) = Bakery::Cake.new(tiers: 2, piping: 0, icing: Bakery::Sample::PINK, **parts)
  def picture(cake) = Presenter.new(cake).fitting(SIDE, SIDE)

  # The color at a point of the picture, as four numbers from 0 to 255.
  def color(cake, x, y)
    pixels = Step::Pointer.new(:uint8, count: SIDE * SIDE * 4)
    space = Step.cg_color_space_create_with_name(Step.kCGColorSpaceSRGB)
    context = Step.cg_bitmap_context_create(pixels, SIDE, SIDE, 8, SIDE * 4, space, Step::KCGImageAlphaPremultipliedLast)
    Step.cg_context_translate_ctm(context, 0, SIDE)
    Step.cg_context_scale_ctm(context, 1, -1)
    Bakery::Painter.paint(context, picture(cake).picture)
    Array.new(4) { |part| pixels[(((y.floor * SIDE) + x.floor) * 4) + part] }
  end

  def test_a_cake_stands_where_it_is_told_whatever_the_cake_and_the_room
    [[1, 200], [5, 200], [3, 1_000]].each do |tiers, width|
      picture = Presenter.new(Bakery::Cake.new(tiers:)).standing(width, 220)
      bottom = picture.tiers.last

      assert_in_delta 220 - (Presenter::STAND * picture.points), bottom.top + bottom.height, 0.001
      assert_operator picture.tiers.first.top, :>=, 0
      assert_operator picture.tiers.map { |tier| tier.width }.max, :<=, width
      assert_operator Presenter.new(Bakery::Cake.new(tiers:)).standing(width, 220, 60).tiers.first.top, :>=, 60
    end
  end

  # A view can draw before it has a size, and what floats over it can leave no room for the cake.
  def test_a_cake_with_no_room_has_no_shapes
    presenter = Presenter.new(Bakery::Cake.new(tiers: 2, piping: 5))

    [presenter.fitting(0, 0), presenter.fitting(SIDE, 0), presenter.standing(200, 60, 60), presenter.standing(200, 40, 60)].each do |drawing|
      assert_equal [0.0, []], [drawing.points, drawing.picture.shapes]
    end
  end

  def test_a_tier_has_the_color_of_the_icing
    tier = picture(cake).tiers.last
    found = color(cake, tier.left + (tier.width / 2), tier.top + (tier.height / 2))

    Bakery::Sample::PINK.to_field.zip(found).each { |amount, part| assert_in_delta amount * 255, part, 3 }
  end

  # The first and the last pearl at the foot of the tier, and between them no gap at their middles.
  def test_pearls_go_from_edge_to_edge_of_a_tier
    dark = cake(icing: Bakery::Sample::COCOA, piping: 1)
    tier = picture(dark).tiers.last
    size = Bakery::Presenters::CakeShapes::PEARL * picture(dark).points
    count = (tier.width / size).floor
    first = tier.left + ((tier.width - ((count - 1) * size)) / 2)
    [0, 1, count - 1].each do |pearl|
      assert_operator color(dark, first + (pearl * size), tier.top + tier.height - (size * 0.25)).first, :>, 200, "pearl #{pearl} of #{count}"
    end
  end

  # A list's picture of a cake is 52 points wide and high, at three pixels each.
  SMALL = 156
  # A sheet, a cake with corners, one tier, and as many as six.
  CAKES = [{ tiers: 1 }, { tiers: 3 }, { tiers: 6 }, { shape: "Sheet", sizes: [Bakery::Size.of([18, 26])] }, { shape: "Hexagon", tiers: 2 }, { tiers: 1, icing: Bakery::Sample::COCOA }].freeze

  def pixels(cake, side)
    found = Step::Pointer.new(:uint8, count: side * side * 4)
    space = Step.cg_color_space_create_with_name(Step.kCGColorSpaceSRGB)
    context = Step.cg_bitmap_context_create(found, side, side, 8, side * 4, space, Step::KCGImageAlphaPremultipliedLast)
    Step.cg_context_translate_ctm(context, 0, side)
    Step.cg_context_scale_ctm(context, 1, -1)
    Bakery::Painter.paint(context, Presenter.new(cake).fitting(side, side).picture)
    bytes = found.read_bytes(side * side * 4).bytes
    bytes.each_slice(4).to_a
  end

  # Where the piping shows: the pixels that are clearly another color than without it.
  def piped(parts, level, side)
    bare = pixels(Bakery::Cake.new(**parts, piping: 0), side)
    pixels(Bakery::Cake.new(**parts, piping: level), side).each_with_index.filter_map { |color, at| at if color.zip(bare[at]).sum { |one, other| (one - other).abs } > 40 }
  end

  def test_each_step_of_the_piping_keeps_what_the_one_below_has_and_adds_to_it_as_small_as_in_a_list
    CAKES.each do |parts|
      (1..5).map { |level| piped(parts, level, SMALL) }.unshift([]).each_cons(2).with_index(1) do |(below, here), level|
        assert_operator (here - below).size, :>=, 30, "step #{level} of #{parts} adds too little"
        assert_operator (below - here).size, :<=, below.size / 10, "step #{level} of #{parts} loses what the one below has"
      end
    end
  end

  # A later version of the app can have a step more, and more tiers.
  def test_a_cake_with_more_than_this_version_draws_has_the_most_that_it_does
    parts = { sizes: Array.new(13) { |at| Bakery::Size.new(across: 6 + at) } }

    assert_equal piped(parts, 5, SIDE), piped(parts, 6, SIDE)
  end

  def test_no_step_of_the_piping_is_where_the_message_is
    CAKES.each do |parts|
      picture = picture(Bakery::Cake.new(**parts))
      message = picture.message
      # The letters are three quarters of that room high, and their line a fifth more.
      margin = message.height * 0.05
      room = [(message.left + (message.width * 0.07)).ceil...(message.left + (message.width * 0.93)).floor,
              (message.top + margin).ceil...(message.top + message.height - margin).floor]
      under = piped(parts, 5, SIDE).select { |at| room[0].cover?(at % SIDE) && room[1].cover?(at / SIDE) }

      assert_empty under, "piping in the message's room on #{parts}"
    end
  end

  # The bytes of a picture that is `side` pixels wide and high, drawn at so many pixels to a point.
  def bytes_of(cake, side, scale)
    pixels = Step::Pointer.new(:uint8, count: side * side * 4)
    space = Step.cg_color_space_create_with_name(Step.kCGColorSpaceSRGB)
    context = Step.cg_bitmap_context_create(pixels, side, side, 8, side * 4, space, Step::KCGImageAlphaPremultipliedLast)
    Step.cg_context_translate_ctm(context, 0, side)
    Step.cg_context_scale_ctm(context, scale, -scale)
    Bakery::Painter.paint(context, Presenter.new(cake).fitting(side / scale, side / scale).picture)
    pixels.read_bytes(side * side * 4).bytes
  end

  # A screen has two or three pixels for each point, and a layer of Core Graphics has one unless it
  # is asked for more. So what is stamped from one has to come out as it does on a screen with one.
  def test_a_large_cake_is_as_sharp_on_a_screen_with_more_pixels_to_a_point
    cake = Bakery::Cake.new(tiers: 1, piping: 5, icing: Bakery::Sample::COCOA)
    apart = bytes_of(cake, 600, 3).zip(bytes_of(cake, 600, 1)).count { |one, other| (one - other).abs > 24 }

    assert_operator apart, :<, 600 * 600 * 4 / 500, "#{apart} bytes differ"
  end

  def test_nothing_is_drawn_beside_the_cake
    assert_equal [0, 0, 0, 0], color(cake, 1, 1)
  end

  def test_the_cake_fits_whatever_it_is
    [1, 5].each do |tiers|
      rects = picture(cake(tiers:)).tiers

      assert_equal tiers, rects.size
      rects.each { |rect| assert_operator rect.left, :>=, 0 }
      assert_operator rects.first.top, :>=, 0
      assert_operator rects.last.top + rects.last.height, :<, SIDE
    end
  end
end
