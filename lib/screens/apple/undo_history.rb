# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "step"

module Bakery
  # Remembers how to undo what somebody did, for the use cases, with the undo manager
  # that a Mac's Undo menu item and an iPhone's shake ask.
  class UndoHistory
    # An act of somebody's, with the press of the pointer that it was made by, if any, and what undoes it.
    class Doing
      attr_reader :undo

      def initialize(act, press, undo)
        @act = act
        @press = press
        @undo = undo
      end

      def same?(act, press) = !press.nil? && [@act, @press] == [act, press]
      def add(undo) = @undo = undo && @undo&.and(undo)
    end

    attr_reader :manager

    # `press` gives what tells one press of the pointer from the next while somebody drags, and nil at
    # any other time.
    def initialize(manager = Step::NSUndoManager.new, press: -> {})
      @manager = manager
      @press = press
    end

    # Forgets it all, for what nothing may undo.
    def clear
      @last = nil
      manager.remove_all_actions
    end

    # The manager calls the block when somebody undoes the act, with the `undo` that is given here. What
    # the block records meanwhile is how to do the act again. An act that somebody does over and over in
    # one drag, as through the colors of a panel, is one to undo: the first block then gets each `undo`
    # of the drag, put together by `and`.
    def record(act, undo = nil, &back)
      press = @press.call
      last = @last
      return last.add(undo) if last&.same?(act, press)

      doing = @last = Doing.new(act, press, undo)
      manager.register_undo_with_target(manager) do |_manager|
        @last = nil
        back.call(doing.undo)
      end
      manager.action_name = act
    end
  end
end
