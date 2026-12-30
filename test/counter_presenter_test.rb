# frozen_string_literal: true

# The counter that a cake on show stands on, as plain data. It needs no Step.
require "minitest/autorun"
require_relative "../lib/adapters/showpieces/counter_presenter"

class CounterPresenterTest < Minitest::Test
  WIDTH = 200
  HEIGHT = 300
  BASE = 220

  def counter(dark: false, width: WIDTH, height: HEIGHT, base: BASE) = Bakery::Presenters::CounterPresenter.new.present(width, height, base, dark:).shapes
  def fills(shapes) = shapes.grep(Bakery::ViewModels::Rectangle)

  # The color that shows at a place: of what is painted there last.
  def at(shapes, left, top) = fills(shapes).reverse.find { |fill| (fill.left...(fill.left + fill.width)).cover?(left) && (fill.top...(fill.top + fill.height)).cover?(top) }&.paint
  def brightness(paint) = (paint.red + paint.green + paint.blue) / 3

  # What goes under a sidebar or a bar is drawn from the edges, so nothing there may be left empty.
  def test_it_leaves_nothing_of_its_room_empty
    [[WIDTH, HEIGHT, BASE], [390.5, 844.0, 640.25], [71, 500, 460.5]].each do |width, height, base|
      shapes = counter(width:, height:, base:)
      places = [0, width.floor].product((0...height.ceil).to_a)

      assert_empty(places.reject { |left, top| at(shapes, left, top) || left >= width.ceil })
    end
  end

  def test_there_is_a_wall_above_the_counter_and_a_front_below_the_top_that_a_stand_is_on
    wall, top, front = [20, BASE - 1, HEIGHT - 1].map { |y| brightness(at(counter, 20, y)) }

    assert_operator wall, :>, top
    assert_operator top, :>, front
  end

  def test_it_is_dark_in_the_dark
    light, dark = [false, true].map { |dark| (0...HEIGHT).map { |y| brightness(at(counter(dark:), 0, y)) } }

    assert_operator light.min, :>, dark.max
  end

  def test_each_row_of_tiles_is_half_a_tile_along
    joints = fills(counter).select { |fill| fill.width == 2 }.group_by(&:top).sort.reverse.map { |_, row| row.map(&:left).first }

    assert_equal [0, 36, 0, 36], joints.first(4)
  end

  def test_a_view_can_change_nothing_of_it = assert(Ractor.shareable?(Bakery::Presenters::CounterPresenter.new.present(WIDTH, HEIGHT, BASE, dark: false)))
end
