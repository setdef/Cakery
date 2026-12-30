# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

Step.framework("CoreGraphics")

module Bakery
  module MacOS
    # What is made before somebody asks for it, since AppKit takes longer to make it than somebody
    # should wait: windows, rooms that nobody has been to, and tabs. The app answers nobody meanwhile. So
    # each is made in parts, one in a turn, and only while nobody touches the keyboard or the pointer:
    # whoever is about to click has just moved the pointer there.
    class Ahead
      # For how long nobody has touched either by then, in seconds.
      QUIET = 0.5
      # Between two of them, for what else the app has to do.
      BETWEEN = 0.1

      # Whether nobody has touched the Mac for that long, in this app or another.
      def self.quiet? = Step.cg_event_source_seconds_since_last_event_type(Step::KCGEventSourceStateCombinedSessionState, Step::KCGAnyInputEventType) >= QUIET

      # `makes` has what begins each kind of window, by its name, and another each time that somebody
      # takes one. It gives nil for one that can't begin now. Whatever that gives has `parts`, blocks that each make a part of it, and a `window`,
      # which makes all that is still missing. `first` and `once` have blocks for what is made only
      # once, before the windows and after them.
      def initialize(makes, first: [], once: [], quiet: Ahead.method(:quiet?))
        @makes = makes
        @first = first.dup
        @once = once.dup
        # The kind that was begun last, and what is missing of it.
        @begun = nil
        @parts = []
        @quiet = quiet
        @ready = {}
      end

      # Gives the window of that kind, whole, and has another take its place. The block makes one that
      # couldn't begin ahead.
      def take(kind)
        get_ready
        @parts.clear if kind == @begun
        (@ready.delete(kind) || @makes.fetch(kind).call || yield).tap(&:window)
      end

      # Makes what is missing, one in each turn.
      def get_ready
        @timer&.invalidate
        @timer = Step::NSTimer.scheduled_timer_with_time_interval(BETWEEN, repeats: true) { |timer| make_one || timer.invalidate if @quiet.call }
      end

      # Lets go of all of it, as once another bakery takes the place of this one.
      def let_go
        @timer&.invalidate
        @once.clear
        @parts.clear
        # This makes what is missing of one: Ruby sees what leads from a view back to its window, and
        # nothing of a view that is in none.
        @ready.each_value { |one| one.window.close }
        @ready.clear
      end

      private

      # Whether one was missing.
      def make_one
        one = @first.shift || next_part || @once.shift or return false
        one.call
        true
      end

      # What makes the next part of a window, or nil when all of them are there.
      def next_part
        begin_another if @parts.empty?
        @parts.shift
      end

      def begin_another
        @makes.each do |kind, make|
          one = make.call unless @ready.key?(kind)
          next unless one

          @begun = kind
          @ready[kind] = one
          return @parts = one.parts.to_a
        end
      end
    end
  end
end
