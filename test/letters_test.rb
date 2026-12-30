# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

# The letters of a message with the looks of its words, as a Mac makes them, with no window.
require "minitest/autorun"
require_relative "../lib/main/core"
require_relative "../lib/adapters/cakes/cake_presenter"
require_relative "../lib/screens/apple/letters"
require_relative "../lib/main/sample"
require_relative "nothing_unheard"

Step.framework("AppKit")

class LettersTest < Minitest::Test
  Bakery::DrawnCake.presenting = Bakery::Presenters::CakePresenter.method(:new)
  LETTERS = Bakery::Letters.new(Step::NSFont, Step::NSColor)
  RED = { "color" => [1.0, 0.0, 0.0] }.freeze

  def cake(*pieces, **parts)
    message = pieces.map(&:first).join
    Bakery::Presenters::LooksPresenter.new.look(Bakery::Telling.look(Bakery::Cake.new(message:, lettering: Bakery::Lettering.of(pieces, message), **parts)))
  end

  def picture(cake, side = 400) = Bakery::DrawnCake.of(cake).fitting(side, side)
  # What the letters at a place are drawn with.
  def at(string, place) = string.attributes_at_index(place, effective_range: nil)
  def font(string, place) = at(string, place)[Step::NSFontAttributeName]

  def test_each_piece_has_its_own_size_and_color
    letters = LETTERS.fitting(cake(["Happy ", {}], ["Wren", { "size" => 2.0, **RED }]), picture(cake(["", {}])))

    assert_equal "Happy Wren", letters.string.to_s
    assert_in_delta 2.0, font(letters, 6).point_size / font(letters, 0).point_size
    color = at(letters, 6)[Step::NSForegroundColorAttributeName]

    assert_equal [1.0, 0.0, 0.0], [color.red_component, color.green_component, color.blue_component]
  end

  # However large somebody made some of them, on any cake, in any size, and in a font with tall letters.
  # AppKit rounds the height of a line up to whole points, above its foot and below it.
  def test_the_letters_stay_on_their_tier
    [{ tiers: 1 }, { tiers: 5 }, { shape: "Sheet" }].each do |parts|
      [52, 400].each do |side|
        [["Wren", { "size" => 3.0, "style" => %w[bold italic] }], ["Congratulations to everybody, Wren", { "size" => 0.5 }]].each do |piece|
          ["Snell Roundhand", "Zapfino"].each do |font|
            tier = picture(it = cake(["A ", {}], piece, font:, **parts), side)
            size = LETTERS.fitting(it, tier).size

            assert_operator size.width, :<=, tier.message.width
            assert_operator size.height, :<=, tier.tallest + 2, "#{font}, #{parts} at #{side}: #{piece}"
          end
        end
      end
    end
  end

  # Few fonts for cakes have letters that lean, and some have no bold ones.
  def test_bold_italic_and_underlined_words_show_in_every_font
    Bakery::Presenters::CakeFormPresenter::FONTS.+(["Zapfino"]).each do |name|
      plain, *others = [[], %w[bold], %w[italic], %w[underline], %w[bold italic]].map { |style| at(LETTERS.of(cake(["Wren", { "style" => style }], font: name), 20.0), 0) }

      others.each { |look| refute look.is_equal_to_dictionary(plain), name }
      assert_equal others.size, others.map { |look| look.to_h.reject { |key, _| key == Step::NSForegroundColorAttributeName }.to_a.map(&:inspect) }.uniq.size, name
    end
  end

  def test_words_without_a_color_are_light_on_dark_icing
    dark = at(LETTERS.of(cake(["Wren", {}], icing: Bakery::Sample::COCOA), 20.0), 0)[Step::NSForegroundColorAttributeName]

    assert_in_delta 1.0, dark.red_component
  end

  def test_a_cake_without_a_message_has_no_letters
    assert_equal 0, LETTERS.fitting(cake(["", {}]), picture(cake(["", {}]))).length
  end
end
