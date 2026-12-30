# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # A small panel that floats over other windows, for whoever waits for the oven.
    class TimerPanel < Step::NSObject
      attr_reader :panel

      alias window panel

      def initialize(desk)
        super()
        @controller, @shown = desk.house.baking
        @spinner = Step::NSProgressIndicator.new
        @spinner.style = Step::NSProgressIndicatorStyleSpinning
        @spinner.displayed_when_stopped = false
        @text = Build.label("")
        @text.font = Step::NSFont.monospaced_digit_system_font_of_size(15, weight: Step::NSFontWeightMedium)
        @panel = floating(Build.fill(Step::NSView.new, Build.row(@spinner, @text), margin: 16))
        desk.memory.window(panel, "timer")
        desk.watch { |what| refresh if %i[oven orders].include?(what) }
        center = Step::NSWorkspace.shared_workspace.notification_center
        center.add_observer(self, selector: :options_changed, name: Step::NSWorkspaceAccessibilityDisplayOptionsDidChangeNotification, object: nil)
        refresh
      end

      # Somebody turned on Reduce Motion, or off, or another setting of the display.
      def options_changed(_notification) = refresh

      # Takes the observer back, once another bakery has a panel of its own. Step keeps an observer
      # until then, and this one has all of the bakery.
      def let_go = Step::NSWorkspace.shared_workspace.notification_center.remove_observer(self)

      private

      def floating(content)
        style = Step::NSWindowStyleMaskTitled | Step::NSWindowStyleMaskClosable | Step::NSWindowStyleMaskUtilityWindow | Step::NSWindowStyleMaskNonactivatingPanel
        Step::NSPanel.alloc.init_with_content_rect(Step::CGRect[200, 200, 260, 56], style_mask: style, backing: Step::NSBackingStoreBuffered, defer: false).tap do |panel|
          panel.title = Named[:baking, :oven_timer]
          panel.floating_panel = true
          panel.content_view = content
        end
      end

      def refresh
        @controller.look
        spin
        @text.string_value = @shown.timer
      end

      # The spinner turns for as long as something bakes. It isn't there for somebody who has Reduce
      # Motion turned on, since one that stands still looks like an app that hangs.
      def spin
        turns = Build.motion? && !@shown.next_out.nil?
        @spinner.hidden = !turns
        turns ? @spinner.start_animation(nil) : @spinner.stop_animation(nil)
      end
    end
  end
end
