# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "step"
require_relative "log"

Step.framework("UserNotifications")

module Bakery
  # Has the system show reminders at their times, on a Mac, an iPhone, or an iPad, for RemindStaff.
  # They are local notifications, so the system has all of each beforehand, and shows it whether or
  # not the app runs.
  #
  # A program with no app around it, such as one from a clone, ends as it asks for the center of its
  # notifications, since these are an app's. So whoever makes one of these has to look for that first.
  #
  # The system calls back on other threads, and every block here is called on the main one.
  class Notifications
    MINE = "Reminder"
    WISHES = "Reminders"

    # `settings` has what somebody chose on this device, which is nobody else's. An app can have the
    # bakery of a trial too, with notifications of its own, so `trial` gives the names here.
    def initialize(center = Step::UNUserNotificationCenter.current_notification_center, settings = Step::NSUserDefaults.standard_user_defaults, trial:)
      @mine = "#{trial.name(MINE)} "
      @wishes_key = trial.name(WISHES)
      @center = center
      @settings = settings
      @log = Log.new("notifications")
      @finished = []
      # The system wants to have it before the app has started. It doesn't hold it.
      center.delegate = @answers = Answers.new(self)
    end

    def wishes = @settings.dictionary_for_key(@wishes_key).to_h
    def wishes=(wishes)
      @settings.set_object(wishes, for_key: @wishes_key)
    end

    # Each kind is a category, which has the buttons that a notification of it shows.
    def kinds=(kinds)
      @kinds = kinds
      categories = kinds.map do |name, kind|
        actions = kind.answers.map { |answer, title| Step::UNNotificationAction.action_with_identifier(answer, title:, options: Step::UNNotificationActionOptionNone) }
        Step::UNNotificationCategory.category_with_identifier(name, actions:, intent_identifiers: [], hidden_previews_body_placeholder: kind.hidden, options: Step::UNNotificationCategoryOptionNone)
      end
      @center.notification_categories = Step::NSSet.set_with_array(categories)
    end

    def look(&found)
      @center.get_notification_settings_with_completion_handler do |settings|
        standing = { Step::UNAuthorizationStatusNotDetermined => :unasked, Step::UNAuthorizationStatusDenied => :refused }.fetch(settings.authorization_status, :allowed)
        soon { found.call(standing) }
      end
    end

    # An app that isn't signed is refused at once, and nobody is asked.
    def ask(&done)
      @center.request_authorization_with_options(Step::UNAuthorizationOptionAlert | Step::UNAuthorizationOptionSound) do |_allowed, error|
        failed("ask", error) if error
        soon(&done)
      end
    end

    def when_answered(&block) = @answered = block
    def when_due(&block) = @due = block

    # Finds out what the system has, and puts right what differs. Another change can come meanwhile,
    # which is put right after that. So there is never more than one at it, and the last one counts.
    def keep(reminders, &done)
      @finished << done if done
      @wanted = reminders
      compare unless @comparing
    end

    # What the Answers got: the identifier of a notification, and what somebody chose.
    def answered(identifier, action, handler)
      finish = -> { handler&.call }
      soon do
        id = identifier.delete_prefix(@mine)
        answer = action == Step::UNNotificationDefaultActionIdentifier ? :open : action
        @answered && id != identifier ? @answered.call(id, answer, finish) : finish.call
      end
    end

    # What the Answers got of a notification whose time has come while somebody is at work in the app.
    def due(identifier)
      soon { @due&.call(identifier.delete_prefix(@mine)) if identifier.start_with?(@mine) }
    end

    private

    def soon(&) = Step.on_main_async(&)

    def compare
      wanted = @comparing = @wanted
      @center.get_pending_notification_requests_with_completion_handler do |requests|
        pending = mine(requests)
        @center.get_delivered_notifications_with_completion_handler do |notifications|
          shown = mine(notifications.map(&:request))
          soon { put_right(wanted, pending, shown) }
        end
      end
    end

    def mine(requests) = requests.map { |request| request.identifier.to_s }.select { |identifier| identifier.start_with?(@mine) }

    def put_right(wanted, pending, shown)
      by_identifier = wanted.to_h { |reminder| [@mine + reminder.id, reminder] }
      # One that is due this second would never show.
      ahead = by_identifier.select { |_, reminder| reminder.at > Time.now + 1 }
      gone = shown - by_identifier.keys
      stale = pending - ahead.keys
      @center.remove_delivered_notifications_with_identifiers(gone) if gone.any?
      @center.remove_pending_notification_requests_with_identifiers(stale) if stale.any?
      add(ahead.except(*pending)) { compared(wanted) }
    end

    # The block is called once the system has them all.
    def add(reminders, &done)
      return done.call if reminders.empty?

      left = reminders.size
      reminders.each do |identifier, reminder|
        @center.add_notification_request(request(identifier, reminder)) do |error|
          failed("add", error) if error
          soon { done.call if (left -= 1).zero? }
        end
      end
    end

    def compared(wanted)
      return compare unless @wanted.equal?(wanted)

      @comparing = nil
      @finished.shift(@finished.size).each(&:call)
    end

    def request(identifier, reminder)
      kind = @kinds.fetch(reminder.kind)
      content = Step::UNMutableNotificationContent.new
      content.title = reminder.title
      content.body = reminder.text
      content.sound = Step::UNNotificationSound.default_sound
      content.category_identifier = reminder.kind
      content.thread_identifier = kind.group
      content.interruption_level = kind.urgent ? Step::UNNotificationInterruptionLevelTimeSensitive : Step::UNNotificationInterruptionLevelActive
      trigger = Step::UNCalendarNotificationTrigger.trigger_with_date_matching_components(components(reminder), repeats: false)
      Step::UNNotificationRequest.request_with_identifier(identifier, content:, trigger:)
    end

    # A time on the bakery's clock has no zone, so it is the same on a device that is elsewhere by
    # then. A moment has one. Either way the calendar is Gregorian, whichever the device shows.
    def components(reminder)
      time = reminder.by_clock ? reminder.at.getlocal : reminder.at.getutc
      Step::NSDateComponents.new.tap do |parts|
        parts.calendar = Step::NSCalendar.calendar_with_identifier(Step::NSCalendarIdentifierGregorian)
        parts.time_zone = Step::NSTimeZone.time_zone_for_seconds_from_gmt(0) unless reminder.by_clock
        parts.year = time.year
        parts.month = time.month
        parts.day = time.day
        parts.hour = time.hour
        parts.minute = time.min
        parts.second = time.sec
      end
    end

    def failed(what, error) = @log.error(error.localized_description.to_s, public: "The notification center refused to #{what}: #{error.domain} #{error.code}.")

    # Hears what somebody did with a notification.
    class Answers < Step::NSObject
      adopt :UNUserNotificationCenterDelegate

      def initialize(notifications)
        super()
        @notifications = notifications
      end

      # Both methods of the protocol start with userNotificationCenter:, so in Ruby they are one. While
      # somebody is at work in the app, the app tells them itself, and the system makes the sound alone.
      def user_notification_center(_center, with_completion_handler:, will_present_notification: nil, did_receive_notification_response: nil)
        response = did_receive_notification_response
        return @notifications.answered(response.notification.request.identifier.to_s, response.action_identifier.to_s, with_completion_handler) if response

        @notifications.due(will_present_notification.request.identifier.to_s)
        with_completion_handler.call(Step::UNNotificationPresentationOptionSound)
      end
    end
  end
end
