# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # Tells whoever is at work in the office that a cake is done, or that somebody comes soon, over
    # whichever window they are in. It leaves the keyboard where it is, so nobody loses what they were
    # typing. One is there at a time, and the next comes once somebody has seen to it.
    class DuePanel < Step::NSObject
      WIDTH = 300

      attr_reader :panel

      alias window panel

      # The block gets the id of an order that somebody wants to see.
      def initialize(reminders, &shown)
        super()
        @controller, @reminders = reminders
        @shown = shown
        @panel = floating
      end

      # Shows what there is to tell now, or goes.
      def show
        before = @due
        @controller.look_at_due
        @due = due = @reminders.due.first
        return if due == before
        return panel.order_out(nil) unless due

        fill(due)
        panel.order_front(nil)
        say(due) unless before&.id == due.id
      end

      # The button has the place of its answer.
      def answer(sender) = @due&.then { |due| @controller.say(due.id, due.answers.keys.fetch(sender.tag)) }
      def show_order(_sender) = see_to { |due| @shown.call(due.order) }
      def put_away(_sender) = see_to { nil }

      private

      def see_to
        due = @due or return
        @controller.put_away(due.id)
        yield due
      end

      def fill(due)
        answers = due.answers.values.each_with_index.map { |title, place| Build.button(title, self, :answer).tap { |button| button.tag = place } }
        rest = Build.row(Build.button(Named[:staff, :show_order], self, :show_order), Build.button(Named[:staff, :close], self, :put_away))
        content = Build.fill(Step::NSView.new, Build.column(Build.title(due.title), Build.explanation(due.text, WIDTH), *answers, rest, spacing: 10), margin: 16)
        panel.content_view = content
        panel.set_content_size(content.fitting_size)
        place
      end

      # Where macOS has its notifications.
      def place
        screen = Step::NSScreen.main_screen&.visible_frame or return
        size = panel.frame.size
        panel.set_frame_origin(Step::CGPoint[screen.origin.x + screen.size.width - size.width - 16, screen.origin.y + screen.size.height - size.height - 16])
      end

      # For somebody who can't see it. The Order menu has the same answers for the keyboard.
      def say(due) = MacOS.announce("#{due.title}. #{due.text}")

      def floating
        style = Step::NSWindowStyleMaskTitled | Step::NSWindowStyleMaskUtilityWindow | Step::NSWindowStyleMaskNonactivatingPanel
        Step::NSPanel.alloc.init_with_content_rect(Step::CGRect[0, 0, WIDTH, 100], style_mask: style, backing: Step::NSBackingStoreBuffered, defer: false).tap do |panel|
          panel.title = Office::NAME
          panel.floating_panel = true
          panel.becomes_key_only_if_needed = true
          Build.outlives_closing(panel)
        end
      end
    end
  end
end
