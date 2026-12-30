# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

# What the app has the system show, with a center of notifications that stands in for the system's:
# a program with no app around it can't have that one.
require "minitest/autorun"
require_relative "fake_history"
require_relative "../lib/main/core"
require_relative "../lib/devices/notifications"
require_relative "nothing_unheard"

class NotificationsTest < Minitest::Test
  # Answers as the system's does, on another thread, and a while later.
  class Center
    Answer = Struct.new(:authorization_status)
    Shown = Struct.new(:request)

    attr_accessor :delegate, :notification_categories, :status, :meanwhile
    attr_reader :pending, :shown, :log

    def initialize
      @status = Step::UNAuthorizationStatusAuthorized
      @pending = {}
      @shown = {}
      @log = []
    end

    def get_notification_settings_with_completion_handler(&) = later { yield Answer.new(status) }
    def request_authorization_with_options(options) = later { yield((log << options) && true, nil) }
    def get_delivered_notifications_with_completion_handler(&) = later { yield shown.values.map { |request| Shown.new(request) } }

    def get_pending_notification_requests_with_completion_handler(&)
      log << :look
      later { yield pending.values }
      meanwhile&.call
    end

    def add_notification_request(request)
      log << [:add, request.identifier.to_s]
      pending[request.identifier.to_s] = request
      later { yield nil }
    end

    def remove_pending_notification_requests_with_identifiers(gone) = remove(pending, gone)
    def remove_delivered_notifications_with_identifiers(gone) = remove(shown, gone)

    # The time of a request has come.
    def show = shown.merge!(pending) && pending.clear

    private

    def remove(from, gone)
      log << [:remove, *gone]
      gone.each { |identifier| from.delete(identifier) }
    end

    def later(&) = Thread.new(&)
  end

  # Remembers what the app gives it, as the file of an app's settings does.
  class Settings
    def initialize = @kept = {}
    def dictionary_for_key(key) = @kept[key]
    def set_object(value, for_key:) = @kept[for_key] = value
  end

  def setup
    @center = Center.new
    @settings = Settings.new
    @notifications = Bakery::Notifications.new(@center, @settings, trial: Bakery::Trial.new)
    @notifications.kinds = Bakery::RemindStaff.kinds(Bakery::Presenters::ElsewherePresenter.new)
  end

  def reminder(order = "a1", kind: "cake", at: Time.now + 3600, by_clock: false, text: "Ansel Birch") = Bakery::RemindStaff::Reminder.new(kind:, order:, at:, by_clock:, title: "A Cake Is Done", text:)

  # Waits for what the block is given to call, as an app's main thread does.
  def wait
    done = false
    yield -> { done = true }
    500.times { done ? break : Step.cf_run_loop_run_in_mode(Step::KCFRunLoopDefaultMode, 0.01, false) }

    assert done, "nobody called back"
  end

  def keep(*reminders) = wait { |done| @notifications.keep(reminders, &done) }
  def identifiers(*reminders) = reminders.map { |one| "Reminder #{one.id}" }

  def test_the_system_has_what_there_is_to_say
    one = reminder
    keep(one)
    request = @center.pending.fetch(identifiers(one).first)
    content = request.content

    assert_equal ["A Cake Is Done", "Ansel Birch", "cake"], [content.title.to_s, content.body.to_s, content.category_identifier.to_s]
    assert_equal Step::UNNotificationInterruptionLevelTimeSensitive, content.interruption_level
    refute_nil content.sound
    assert_in_delta one.at.to_i, request.trigger.next_trigger_date.time_interval_since1970, 1
  end

  def test_the_cakes_are_a_group_and_the_pickups_another
    all = [reminder, reminder("b2", kind: "cake to look at"), reminder("c3", kind: "pickup")]
    keep(*all)

    assert_equal(%w[cakes cakes pickups], identifiers(*all).map { |one| @center.pending.fetch(one).content.thread_identifier.to_s })
  end

  def test_a_moment_has_a_zone_and_a_time_on_the_clock_has_none
    moment = reminder(at: Time.now + 3600)
    clock = reminder("b2", kind: "pickup", by_clock: true, at: Time.new(2099, 7, 1, 11, 30))
    keep(moment, clock)
    parts = identifiers(moment, clock).map { |one| @center.pending.fetch(one).trigger.date_components }

    assert_equal [0, nil], (parts.map { |one| one.time_zone&.seconds_from_gmt })
    assert_equal [2099, 7, 1, 11, 30, 0], %i[year month day hour minute second].map { |part| parts.last.public_send(part) }
    assert_equal [Step::NSCalendarIdentifierGregorian.to_s], parts.map { |one| one.calendar.calendar_identifier.to_s }.uniq
  end

  def test_only_what_differs_is_put_right
    stays, goes = reminder, reminder("b2")
    keep(stays, goes)
    @center.log.clear
    comes = reminder("c3")
    keep(stays, comes)

    assert_equal [:look, [:remove, *identifiers(goes)], [:add, *identifiers(comes)]], @center.log
    @center.log.clear
    keep(stays, comes)

    assert_equal [:look], @center.log
  end

  def test_what_is_on_the_screen_goes_once_it_is_wrong
    right, wrong = reminder, reminder("b2")
    keep(right, wrong)
    @center.show
    keep(right.with(at: right.at))

    assert_equal identifiers(right), @center.shown.keys
  end

  def test_a_change_that_comes_in_the_middle_counts
    first, last = reminder, reminder("b2")
    @center.meanwhile = lambda do
      @center.meanwhile = nil
      @notifications.keep([last])
    end
    keep(first)

    assert_equal identifiers(last), @center.pending.keys
  end

  def test_what_is_past_is_left_out
    keep(reminder(at: Time.now - 60), reminder("b2", at: Time.now))

    assert_empty @center.pending
  end

  def test_what_is_not_the_bakery_s_stays
    @center.pending["Reminder.Tuesday a1 cake"] = Step::UNNotificationRequest.request_with_identifier("Reminder.Tuesday a1 cake", content: Step::UNMutableNotificationContent.new, trigger: nil)
    keep

    assert_equal ["Reminder.Tuesday a1 cake"], @center.pending.keys
  end

  def test_the_buttons_of_each_kind
    categories = @center.notification_categories.all_objects.to_a.to_h { |one| [one.identifier.to_s, one] }

    assert_equal ["It’s Out", "Bake 5 More Minutes", "Bake 10 More Minutes"], categories.fetch("cake").actions.map { |action| action.title.to_s }
    assert_equal "A cake is done.", categories.fetch("cake").hidden_previews_body_placeholder.to_s
    assert_equal 0, categories.fetch("pickup").actions.count
  end

  def test_whether_somebody_lets_the_app
    { Step::UNAuthorizationStatusNotDetermined => :unasked, Step::UNAuthorizationStatusDenied => :refused, Step::UNAuthorizationStatusAuthorized => :allowed }.each do |status, standing|
      @center.status = status
      found = nil
      wait { |done| @notifications.look { |one| (found = one) && done.call } }

      assert_equal standing, found
    end
  end

  def test_somebody_is_asked_for_alerts_and_sounds
    wait { |done| @notifications.ask(&done) }

    assert_equal [Step::UNAuthorizationOptionAlert | Step::UNAuthorizationOptionSound], @center.log
  end

  def test_what_somebody_chose_is_kept
    assert_equal({}, @notifications.wishes)
    @notifications.wishes = { "cakes" => true }

    assert_equal({ "cakes" => true }, Bakery::Notifications.new(@center, @settings, trial: Bakery::Trial.new).wishes)
  end

  # What the system hands to the delegate.
  Response = Struct.new(:notification, :action_identifier)

  def respond(identifier, action)
    heard = []
    @notifications.when_answered { |id, answer, finish| heard << [id, answer] && finish.call }
    request = Step::UNNotificationRequest.request_with_identifier(identifier, content: Step::UNMutableNotificationContent.new, trigger: nil)
    wait { |done| Thread.new { @center.delegate.user_notification_center(nil, did_receive_notification_response: Response.new(Center::Shown.new(request), action), with_completion_handler: done) } }
    heard
  end

  def test_an_answer_and_opening_one
    one = reminder

    assert_equal [[one.id, "out"]], respond(identifiers(one).first, "out")
    assert_equal [[one.id, :open]], respond(identifiers(one).first, Step::UNNotificationDefaultActionIdentifier)
    assert_empty respond("Reminder.Tuesday #{one.id}", "out")
  end

  def test_one_that_comes_while_somebody_is_at_work_goes_to_the_app_and_is_only_heard
    one = reminder
    request = Step::UNNotificationRequest.request_with_identifier(identifiers(one).first, content: Step::UNMutableNotificationContent.new, trigger: nil)
    due = shown = nil
    wait do |done|
      @notifications.when_due { |id| (due = id) && done.call }
      @center.delegate.user_notification_center(nil, will_present_notification: Center::Shown.new(request), with_completion_handler: ->(options) { shown = options })
    end

    assert_equal [one.id, Step::UNNotificationPresentationOptionSound], [due, shown]
  end
end
