# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # A sheet on a window, for what somebody fills in and then writes down, or leaves. Return
    # chooses the first button, and Escape the other.
    class Sheet < Step::NSObject
      # AppKit gives the window of a sheet this style as it shows it, and lays out all that is in it again
      # when it had another.
      STYLE = Step::NSWindowStyleMaskTitled | Step::NSWindowStyleMaskClosable | Step::NSWindowStyleMaskDocModalWindow

      # The block writes down what somebody filled in.
      def initialize(title, content, done:, &write_down)
        super()
        @write_down = write_down
        @done = Build.button(done, self, :finish)
        @done.key_equivalent = "\r"
        cancel = Build.button(Named[:common, :cancel], self, :cancel)
        cancel.key_equivalent = "\e"
        @window = Step::NSPanel.alloc.init_with_content_rect(Step::CGRect[0, 0, 0, 0], style_mask: STYLE, backing: Step::NSBackingStoreBuffered, defer: true)
        window.title = title
        @why = Build.note("")
        window.content_view = Build.fill(Step::NSView.new, Build.column(Build.title(title), content, Build.row(@why, Build.space, cancel, @done), spacing: 16), margin: 20)
      end

      attr_reader :window

      # `first` gets the keyboard.
      def open_on(parent, first)
        window.autorecalculates_key_view_loop = true
        parent.begin_sheet(window) { |_response| }
        window.make_first_responder(first)
      end

      # Whether there is something to write down, what the button then says, and why there isn't.
      def ready(complete, done = @done.title, why: nil)
        @done.enabled = complete
        @done.title = done
        @why.string_value = why.to_s
      end

      def finish(_sender)
        # Takes what somebody still types in a field.
        window.make_first_responder(nil)
        @write_down.call
        close
      end

      def cancel(_sender) = close

      private

      def close = window.sheet_parent&.end_sheet(window)
    end
  end
end
