# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "kit"

module Bakery
  module IOS
    # The fonts of the iPhone, for a cake's message.
    class FontChoice < C::NSObject
      adopt :UIFontPickerViewControllerDelegate

      # The block gets the name of the font that somebody picks.
      def initialize(&picked)
        super()
        @picked = picked
      end

      def show(from:, now:)
        fonts = C::UIFontPickerViewController.new
        fonts.selected_font_descriptor = C::UIFontDescriptor.font_descriptor_with_name(now, size: 17.0)
        fonts.delegate = self
        from.present_view_controller(fonts, animated: true, completion: nil)
      end

      def font_picker_view_controller_did_pick_font(fonts)
        @picked.call(C::UIFont.font_with_descriptor(fonts.selected_font_descriptor, size: 17.0).font_name)
      end
    end
  end
end
