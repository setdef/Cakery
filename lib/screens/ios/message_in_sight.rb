# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "kit"

module Bakery
  module IOS
    # Keeps the message that somebody writes on a cake in sight, and puts the sheet back once they are
    # done. Held sideways, an iPhone has little room between the title and the keyboard, or the panel for
    # the format. The cake is drawn small enough there that the whole line of the message shows, and a
    # sheet that has the line elsewhere is scrolled.
    class MessageInSight < C::NSObject
      # `writing` is the CakeWriting that has the message, and `sheet` the DraftSheet that has it.
      def initialize(writing, sheet)
        super()
        @writing = C::WeakRef.new(writing)
        @sheet = C::WeakRef.new(sheet)
        listen(C::UIKeyboardDidChangeFrameNotification, "look")
        # Whoever goes on to another field is there, and not where the cake is.
        [C::UITextFieldTextDidBeginEditingNotification, C::UITextViewTextDidBeginEditingNotification].each { |name| listen(name, "wentOn:") }
      end

      def let_go = C::NSNotificationCenter.default_center.remove_observer(self)

      # Somebody is about to type, and UIKit about to scroll the sheet for that.
      def begin = @before ||= scrolled

      # The panel is about to come, in the place of the keyboard if there is one.
      def make_way
        self.begin
        @typing_at = [@writing.text.low?, scrolled] if @writing.text.first_responder?
        @coming = true
      end

      # The panel once it is there, or nil once it goes.
      def panel=(panel)
        @coming = false
        @panel = panel
        type_on unless panel
        look
      end

      # Has the message in sight, after anything that can have moved it or what covers it.
      def look
        return if @coming || table.window.nil?
        return make_room if @writing.text.low? && covered?

        @writing.room = nil
        go_back unless covered? || @writing.text.first_responder? || keyboard?
      end

      # Somebody scrolled the sheet, and so it stays.
      def forget = @before = @typing_at = nil

      def went_on(notification) = (forget unless notification.object == @writing.text)

      private

      def listen(name, selector) = C::NSNotificationCenter.default_center.add_observer(self, selector:, name:, object: nil)
      def table = @sheet.table_view
      def covered? = @panel || (@writing.text.first_responder? && keyboard?)
      def keyboard? = keyboard_top < table.window.bounds.size.height - table.window.safe_area_insets.bottom - 1

      # How far down somebody has scrolled the sheet, and scrolling it there.
      def scrolled = table.content_offset.y + table.adjusted_content_inset.top
      def scroll_to(down) = table.set_content_offset(C::CGPoint[0.0, down - table.adjusted_content_inset.top], animated: false)

      # Has the sheet where it was as the panel took the place of the keyboard, before that is back. UIKit
      # then leaves it there.
      def type_on
        low, down = @typing_at
        scroll_to(down) if down && low == @writing.text.low?
        @typing_at = nil
      end

      def go_back
        scroll_to(@before) if @before
        forget
      end

      def make_room
        table.layout_if_needed
        under_bar = in_window(table, table.content_offset.y + table.adjusted_content_inset.top)
        room = (@panel ? in_window(@panel.view, 0.0) : keyboard_top) - under_bar
        @writing.room = room
        top = in_window(@writing, @writing.line_top) - under_bar
        scroll_to(scrolled + top) unless top > -0.5 && top + @writing.line_height < room + 0.5
      end

      # Where the keyboard begins, which is the foot of the window without one.
      def keyboard_top = in_window(table, table.keyboard_layout_guide.layout_frame.origin.y)
      def in_window(view, height) = view.convert_point(C::CGPoint[0.0, height], to_view: nil).y
    end
  end
end
