# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "kit"

module Bakery
  module IOS
    # Somebody asking for what the other devices shared, by pulling a list down, by a key, or in the
    # settings. It ends within the time that the app gives iCloud, and says why where nothing came.
    module Looking
      module_function

      # Lets a list be pulled down, where the app can share. `share` is what House#sharing gives, a controller and its view model.
      def pullable(list, share, screen)
        return unless Kit.looked(share).news

        pull = C::UIRefreshControl.new
        Kit.on_change(pull, C::UIControlEventValueChanged, &pulled(share, C::WeakRef.new(screen)))
        list.refresh_control = pull
        # A list with a few orders can be pulled all the same.
        list.always_bounce_vertical = true
      end

      # Made here, since a block holds the variables of the method that made it, and the list, which
      # has the block, is the screen's.
      def pulled(share, screen)
        lambda do |action|
          pull = action.sender
          start(share, screen) { pull.end_refreshing }
        end
      end

      # Says why on `screen`, and calls the block once it is over.
      def start(share, screen, &over)
        controller, sharing = share
        controller.look
        timer = nil
        controller.look_now do
          timer&.invalidate
          over&.call
          sharing.outcome ? say(screen, controller, sharing.outcome) : announce(sharing.spoken)
        end
        timer = C::NSTimer.scheduled_timer_with_time_interval(sharing.longest_look, repeats: false) { |_timer| controller.give_up }
      end

      def say(screen, controller, news)
        # Somebody can have left the screen since they asked.
        return unless screen.weakref_alive? && screen.view.window

        screen.present_view_controller(Kit.question(news.title, news.text, Kit.leaving(Named[:common, :ok]), *(Kit.choice(news.button) { controller.go_ahead } if news.button)), animated: true, completion: nil)
      end

      # Only VoiceOver says it: whoever can see the list saw it stop turning.
      def announce(words) = C.ui_accessibility_post_notification(C::UIAccessibilityAnnouncementNotification, words)
    end
  end
end
