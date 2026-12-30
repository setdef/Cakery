# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "kit"

module Bakery
  module IOS
    # Tells of a text of several lines that somebody types.
    class TextArea < C::NSObject
      adopt :UITextViewDelegate

      # A view for such a text. The block hears of each key, or with `when_left`, of the text that
      # somebody leaves there.
      def self.with(text, when_left: false, &)
        view = C::UITextView.new
        view.font = C::UIFont.preferred_font_for_text_style(C::UIFontTextStyleBody)
        view.adjusts_font_for_content_size_category = true
        view.scroll_enabled = false
        view.background_color = C::UIColor.clear_color
        view.text = text
        view.delegate = new(when_left, &)
        Kit.size(view, height: 100.0)
      end

      def initialize(when_left, &changed)
        super()
        @when_left = when_left
        @changed = changed
      end

      def text_view_did_change(view) = (@changed.call(view.text) unless @when_left)
      def text_view_did_end_editing(view) = (@changed.call(view.text) if @when_left)
    end
  end
end
