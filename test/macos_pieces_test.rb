# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

# The list of AppKit's pieces, against the headers of the SDK that this runs with, so a
# later one can add to them. It reads the list and makes nothing of AppKit's.
require "minitest/autorun"
require "step"
require "step/macos/toolchain"
require_relative "nothing_unheard"

class MacOSPiecesTest < Minitest::Test
  FOLDER = File.expand_path("../lib/screens/macos", __dir__)
  HEADERS = Dir[File.join(Step::Toolchain.sdk, "System/Library/Frameworks/AppKit.framework/Headers", "*.h")]
  # The class above each, by its name.
  ABOVE = HEADERS.flat_map { |path| File.read(path, encoding: "UTF-8").scan(/^[^@\n]*@interface\s+(\w+)\s*(?:<[^>]*>)?\s*:\s*(\w+)/) }.to_h
  SOURCE = File.read(File.join(FOLDER, "pieces.rb"))
  LISTS = Module.new { module_eval(SOURCE[/\A.*?(?=    # A window with both lists)/m] + "  end\nend") }::Bakery::MacOS

  def above(name) = ABOVE.key?(name) ? [ABOVE[name], *above(ABOVE[name])] : []

  def test_every_view_window_and_controller_is_in_the_app_or_left_out_with_a_reason
    pieces = ABOVE.keys.select { |name| above(name).intersect?(%w[NSView NSWindow NSViewController]) }

    assert_empty pieces - LISTS::PIECES.keys - LISTS::LEFT_OUT.keys
    assert_empty LISTS::PIECES.keys & LISTS::LEFT_OUT.keys
    assert_empty (LISTS::PIECES.keys + LISTS::LEFT_OUT.keys).reject { |name| HEADERS.any? { |path| File.read(path, encoding: "UTF-8").match?(/@interface\s+#{name}\b/) } }
  end

  # Whoever opens the file that the list gives finds the piece there.
  def test_each_piece_is_in_the_file_that_the_list_gives
    made_by_others = %w[NSColorPanel NSFontPanel NSPrintPanel NSSearchField NSSplitView NSStatusBarButton NSTabView]
    lost = LISTS::PIECES.reject { |name, (_, file)| File.read(File.join(FOLDER, file)).include?("Step::#{name}") || made_by_others.include?(name) }

    assert_empty lost
  end
end
