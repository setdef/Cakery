# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # A place for a text of several lines, in a form: Tab leaves it for the next control, as
    # in any other field there.
    class TextArea < Step::NSTextView
      def self.sized(width, height, says:)
        alloc.init_with_frame(Step::CGRect[0, 0, width, height]).tap do |area|
          area.accessibility_label = says
          area.font = Step::NSFont.system_font_of_size(13)
          area.allows_undo = true
          area.rich_text = false
          area.autoresizing_mask = Step::NSViewWidthSizable
          area.min_size = Step::CGSize[0, height]
          area.max_size = Step::CGSize[10_000, 10_000]
          area.vertically_resizable = true
        end
      end

      # In a frame that scrolls it.
      def framed
        size = frame.size
        Build.height(Build.width(Build.scroll(self, border: true), size.width), size.height)
      end

      def insert_tab(_sender) = window&.select_next_key_view(self)
      def insert_backtab(_sender) = window&.select_previous_key_view(self)
    end
  end
end
