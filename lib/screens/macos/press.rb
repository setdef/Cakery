# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # Which press of the pointer somebody drags with, so that all that they do in one drag is one step to
    # undo. A panel or a slider tells of each place that the pointer goes over.
    module Press
      # The number of the press, or nil while nobody drags. AppKit doesn't say which press a drag belongs
      # to, so each is counted.
      def self.now
        @count ||= watch
        type = Step::NSApplication.shared_application.current_event&.type
        @count if [Step::NSEventTypeLeftMouseDown, Step::NSEventTypeLeftMouseDragged].include?(type)
      end

      def self.watch
        Step::NSEvent.add_local_monitor_for_events_matching_mask(Step::NSEventMaskLeftMouseDown) do |event|
          @count = @count.to_i + 1
          event
        end
        0
      end
    end
  end
end
