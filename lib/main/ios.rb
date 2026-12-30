# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "step"

Step.framework("UIKit")
Step.framework("UniformTypeIdentifiers")

require_relative "../storage/icloud/copy_in_icloud"
require_relative "../devices/log"
require_relative "../devices/notifications"
require_relative "../adapters/formats/calendar_mark"
require_relative "../adapters/cakes/cake_presenter"
require_relative "../adapters/common/elsewhere_presenter"
require_relative "../adapters/common/phone_names_presenter"
require_relative "presenters"
require_relative "trial"
require_relative "../screens/ios/opening"
require_relative "../screens/ios/helping"

# The bakery at the counter and in the kitchen, on an iPhone or iPad, in UIKit's classes.
module Bakery
  DrawnCake.presenting = Presenters::CakePresenter.method(:new)
  Named.names = Presenters::PhoneNamesPresenter::NAMES

  module IOS
    # How long iOS lets the app run for a notification while nobody sees it, in seconds, with some to
    # spare.
    BRIEFLY = 20.0

    # Hands the main thread to UIKit, which then asks SceneDelegate for the window.
    def self.run
      $stdout.sync = true
      C.ui_application_main(0, nil, nil, "BakeryAppDelegate")
    end

    # The bakery of this device, one for as long as the app runs, whether or not it has a window.
    def self.bakery = @bakery ||= opening(invitations)

    # Opens it where no window does. iOS can start the app without one for a notification that somebody
    # answered on the locked screen, and for one that says that another device shared something.
    def self.open_unseen
      return if bakery.sharing

      controller, shown = bakery.door
      controller.open
      return if shown.question

      bakery.sharing.first.start { nil }
    end

    # Somebody answered a notification, so the other devices have to hear of that, for which iOS gives
    # the app some time.
    def self.pass_on_the_answer
      open_unseen
      app = C::UIApplication.shared_application
      timer = task = nil
      # iOS ends an app that has yet to say so by then.
      finish = lambda do
        timer&.invalidate
        app.end_background_task(task) if task
        task = nil
      end
      task = app.begin_background_task_with_expiration_handler { finish.call }
      ends = Time.now + BRIEFLY
      timer = C::NSTimer.scheduled_timer_with_time_interval(0.5, repeats: true) { |_timer| finish.call unless Kit.looked(bakery.sharing)&.busy && Time.now < ends }
    end

    # The names of this device's bakery, which differ for a trial of the app.
    def self.trial = @trial ||= Trial.new(ENV["CAKERY_TRIAL"].to_s)
    # The mark of what the app puts into calendars.
    def self.links = @links ||= CalendarMark.new(trial.name(CalendarMark::SCHEME))

    # The bakery that this device keeps. The parts of the app come together here. `invitations` lets
    # somebody into those of others, or is nil where the app can't share.
    def self.opening(invitations = nil)
      bakeries = Bakeries.new(place) { |membership| icloud(membership) }
      Bakery::Opening.new(OpenBakery.new(bakeries.keeper, sample: Sample.method(:visit), log: Log.new("opening"), bakeries:, invitations:, reminders: RemindStaff.new(Notifications.new(trial:), Presenters::ElsewherePresenter.new), pickups:, search:, fetching: CopyInICloud.method(:at)), presenters: Presenters::Phone.new(links))
    end

    # The help, whose pages differ between an iPhone and an iPad.
    def self.help = @help ||= Around.help(read_help)
    def self.read_help = @read_help ||= ReadHelp.new(File.expand_path("../screens/help/#{Kit.pad? ? 'ipad' : 'iphone'}", __dir__))

    # What keeps the pickups in a calendar. iOS ends an app that asks for the calendars without
    # saying why it would see them.
    def self.pickups
      return KeepPickups.new(nil) unless C::NSBundle.main_bundle.object_for_info_dictionary_key("NSCalendarsFullAccessUsageDescription")

      require_relative "../devices/pickup_calendars"
      KeepPickups.new(PickupCalendars.new(trial:, links:), Presenters::ElsewherePresenter.new)
    end

    # What has the system's search find the bakery.
    def self.search
      require_relative "../devices/spotlight"
      return KeepSearch.new unless Spotlight.available?

      index = Spotlight.new(Spotlight.index(trial), trial:) { |cake| C.ui_image_png_representation(CakeView.image(Presenters::LooksPresenter.new.look(cake), C::CGSize[60.0, 60.0])) }
      KeepSearch.new(index, SearchRecord.new(place), Presenters::ElsewherePresenter.new, help: HelpEntries.new(read_help, Presenters::ElsewherePresenter.new))
    end

    # Where iOS has an app keep what it has.
    def self.place
      support = C::NSFileManager.default_manager.url_for_directory(C::NSApplicationSupportDirectory, in_domain: C::NSUserDomainMask, appropriate_for_url: nil, create: true)
      File.join(support.path, trial.name("Bakery"))
    end

    # The way to iCloud, or nil in an app whose Info.plist names no container. CloudKit ends an
    # app that asks for one without the entitlement, and nothing on iOS tells an app which it
    # has. So whoever signs the app says so there. With a Membership, it is the way to somebody
    # else's bakery.
    def self.icloud(membership = nil)
      name = container or return
      require_relative "../storage/icloud/cloud"
      Cloud.new(name, zone: trial.name(Cloud::ZONE), membership:)
    end

    # What lets others into the bakery of this device, and somebody here into theirs, or nil in the
    # same app.
    def self.invitations
      name = container or return
      require_relative "../storage/icloud/cloud"
      require_relative "../storage/icloud/invitations"
      @invitations ||= Invitations.new(name, zone: trial.name(Cloud::ZONE))
    end

    def self.container = C::NSBundle.main_bundle.object_for_info_dictionary_key("BakeryContainer")

    # The window, whose undo manager every view and text field in it finds, so that
    # shaking the iPhone undoes what somebody did in the bakery.
    class Window < C::UIWindow
      attr_accessor :counter

      def undo_manager = counter ? counter.history.manager : super
    end
  end
end

# The application's delegate, which UIApplicationMain makes by its name.
class BakeryAppDelegate < Step::UIResponder
  adopt :UIApplicationDelegate

  # Another device shared something when a notification comes. iOS stops an app that nobody
  # sees once the app says that it is done, and lets one that takes long run less often.
  def application(application, did_finish_launching_with_options: nil, did_receive_remote_notification: nil, fetch_completion_handler: nil)
    unless fetch_completion_handler
      # iOS says what somebody did with a notification only to an app that listens before it has started.
      Bakery::IOS.bakery.reminders.first.when_answered { Bakery::IOS.pass_on_the_answer }
      application.register_for_remote_notifications if Bakery::IOS.container
      return true
    end
    fetch(shares(application), fetch_completion_handler)
    nil
  end

  # Puts the help into the Help menu of the menu bar, with the key that it has on a Mac. iOS asks for
  # other menus here too, such as that of a text.
  def build_menu_with_builder(builder)
    super
    put_help_into(builder, Bakery::IOS.help)
  end

  # Not for an app without pages, `help` being what Around#help gives.
  def put_help_into(builder, help)
    controller, shown = help
    controller.look
    return unless shown.there && builder.system == Step::UIMenuSystem.main_system

    item = Step::UIKeyCommand.command_with_title(shown.title, image: nil, action: "openHelp:", input: "?", modifier_flags: Step::UIKeyModifierCommand, property_list: nil)
    builder.insert_child_menu(Step::UIMenu.menu_with_title("", image: nil, identifier: nil, options: Step::UIMenuOptionsDisplayInline, children: [item]), at_start_of_menu_for_identifier: Step::UIMenuHelp)
  end

  def open_help(_command)
    scenes = Step::UIApplication.shared_application.connected_scenes.all_objects.to_a
    (scenes.find { |scene| scene.activation_state == Step::UISceneActivationStateForegroundActive } || scenes.first)&.delegate&.open_help
  end

  private

  # The controllers of how the bakery of each window is shared, or else of the one that no window shows.
  def shares(application)
    shares = application.connected_scenes.all_objects.filter_map { |scene| scene.delegate&.counter&.share&.first }
    return shares if shares.any?

    Bakery::IOS.open_unseen
    controller, sharing = Bakery::IOS.bakery.sharing
    controller&.look
    sharing&.news ? [controller] : []
  end

  # Says that it is done once every window has what is new, and what iOS will remind somebody of is
  # what is so now.
  def fetch(shares, handler)
    waiting = shares.dup
    done = lambda do
      answer = handler
      handler = nil
      return unless answer

      # What another device took away is gone from the search too, before iOS stops the app.
      result = shares.empty? ? Step::UIBackgroundFetchResultNoData : Step::UIBackgroundFetchResultNewData
      Bakery::IOS.bakery.reminders.first.settle { Bakery::IOS.bakery.search.first.settle { answer.call(result) } }
    end
    return done.call if waiting.empty?

    shares.each do |share|
      share.look_again(at_once: true) do
        waiting.delete(share)
        done.call if waiting.empty?
      end
    end
    Step::NSTimer.scheduled_timer_with_time_interval(Bakery::IOS::BRIEFLY, repeats: false) { |_timer| done.call }
  end
end

# The scene's delegate, which Info.plist has the name of.
class SceneDelegate < Step::UIResponder
  adopt :UIWindowSceneDelegate

  PLACE = "com.setdef.step.bakery.place"

  attr_reader :window, :counter

  # The other method that starts with scene: is for a link that somebody chose while the app was
  # there, so in Ruby they are one.
  def scene(scene, will_connect_to_session: nil, options: nil, open_url_contexts: nil, continue_user_activity: nil)
    return follow(open_url_contexts) if open_url_contexts
    return go_on_with(continue_user_activity) if continue_user_activity

    follow(options.url_contexts)
    options.user_activities.all_objects.to_a.each { |activity| go_on_with(activity) }
    @window = Bakery::IOS::Window.alloc.init_with_window_scene(scene)
    window.tint_color = Step::UIColor.system_pink_color
    @place = place_in(will_connect_to_session)
    @help = Bakery::IOS::Helping.new(window, Bakery::IOS.help)
    @opening = Bakery::IOS::Opening.new(window, Bakery::IOS.bakery, invitations: Bakery::IOS.invitations, help: @help) do |counter|
      @counter = window.counter = counter
      go_back_to_the_place
      puts "The bakery is open"
    end
    invitation = options.cloud_kit_share_metadata
    invitation ? @opening.accept(invitation) : @opening.open
    window.make_key_and_visible
    # Somebody chose a page in the system's search, which can have started the app.
    Bakery::IOS.bakery.search.first.when_help_chosen { |path| Step.on_main_async { @help.open_page(path) } }
    @minutes = Step::NSTimer.scheduled_timer_with_time_interval(60.0, repeats: true) { |_timer| counter&.every_minute }
  end

  # Somebody opened an invitation to a bakery while the app was there. Or they turned the iPad, or made
  # the window larger or smaller, for which the method starts with windowScene: too.
  def window_scene(_scene, user_did_accept_cloud_kit_share_with_metadata: nil, did_update_effective_geometry: nil)
    invitation = user_did_accept_cloud_kit_share_with_metadata
    invitation ? @opening.accept(invitation) : @help&.fit
  end

  # The Help menu of the menu bar, by the application's delegate.
  def open_help = @help.open

  # iOS can let go of a window that nobody has looked at for long, and make another one later.
  def scene_did_disconnect(_scene)
    @minutes&.invalidate
    @opening&.let_go
    @counter = nil
    # An order that somebody wants to see waits for that one.
    Bakery::IOS.bakery.reminders.first.when_opened
    Bakery::IOS.bakery.search.first.when_help_chosen
  end

  # A cake can have got done meanwhile, the day can be another, and somebody can have allowed
  # notifications in the settings of the device.
  def scene_did_become_active(_scene)
    Bakery::IOS.bakery.reminders.first.come_back
    Bakery::IOS.bakery.search.first.settle
    counter&.look_at_the_calendar
    counter&.look_at_the_clock
    counter&.share&.first&.look_again(at_once: true)
  end

  # iOS keeps this while the app isn't open, and gives it back in the scene's session.
  def state_restoration_activity_for_scene(_scene)
    return unless counter

    activity = Step::NSUserActivity.alloc.init_with_activity_type(PLACE)
    activity.add_user_info_entries_from_dictionary(window.root_view_controller.place)
    activity
  end

  private

  # Shows the order that a link leads to, such as that in a pickup's event, once the bakery is there.
  # iOS gives nil for no link as it opens the app, though UIKit's header says a set (iPadOS 27.2.1).
  def follow(contexts)
    contexts&.all_objects.to_a.each { |one| Bakery::IOS.bakery.reminders.first.follow(one.url.absolute_string.to_s) }
  end

  # Does what somebody did with the system's search, once the bakery is there.
  def go_on_with(activity) = Bakery::IOS.bakery.search.first.go_on(activity)

  def place_in(session)
    activity = session.state_restoration_activity
    activity.user_info.to_h if activity&.activity_type == PLACE
  end

  # Once, as the app opens, and not after somebody brought back a copy.
  def go_back_to_the_place
    window.root_view_controller.place = @place if @place
    @place = nil
  end
end
