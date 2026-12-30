# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # A control that shows a part of something, and changes that part as somebody uses it.
    class Entry < Step::NSObject
      attr_reader :control

      # `now` gives what the control is about, or nil. `show` gets the control and that, and
      # `change` the control.
      def initialize(control, now:, show:, change:)
        super()
        @control = control
        @now = now
        @show = show
        @change = change
        control.target = self
        control.action = :use
        control.cell&.sends_action_on_end_editing = true if text?
      end

      # The control then shows what became of it, also when nothing did. A text field also
      # calls this as somebody leaves it without a change.
      def use(_sender)
        return if @now.call.nil?

        @change.call(control) unless text? && text == @shown
        @now.call&.then { |thing| put(thing) }
      end

      # Turns the control on, or off for somebody who may only look.
      def enabled=(enabled)
        control.enabled = enabled
      end

      # Leaves a text alone that somebody types.
      def refresh(now = @now.call) = now&.then { |thing| put(thing) unless typing? }

      private

      def text? = control.is_a?(Step::NSTextField)
      def text = control.string_value
      def typing? = text? && !control.current_editor.nil? && text != @shown

      def put(thing)
        @show.call(control, thing)
        @shown = text if text?
      end
    end
  end
end
