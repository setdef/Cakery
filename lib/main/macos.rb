# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "step"
require_relative "../adapters/common/mac_names_presenter"
require_relative "../screens/apple/letters"
require_relative "../screens/apple/named"
require_relative "../screens/apple/painter"
require_relative "../storage/icloud/copy_in_icloud"
require_relative "../devices/log"
require_relative "../screens/apple/undo_history"
require_relative "../adapters/formats/calendar_mark"
require_relative "../adapters/cakes/cake_presenter"
require_relative "../adapters/common/elsewhere_presenter"
require_relative "presenters"
require_relative "../adapters/common/icon_presenter"
require_relative "../adapters/common/mac_menus_presenter"
require_relative "trial"
require_relative "macos/icloud"

Step.framework("AppKit")

module Bakery
  # The office of the bakery, on a Mac. Each file has one part of it.
  module MacOS
    # Runs until somebody quits. With `pieces`, a menu for Rubyists has where each piece of
    # AppKit's is.
    def self.run(pieces: false)
      take_name
      app = Step::NSApplication.shared_application
      app.activation_policy = Step::NSApplicationActivationPolicyRegular
      way = invitations
      memory = Memory.new(trial)
      app.delegate = Opening.new(Safekeeping.new(opening(way), invitations: way, help: help(memory)), memory, pieces:)
      app.run
    end

    # The names of this device's bakery, which differ for a trial of the app.
    def self.trial = @trial ||= Trial.new(ENV["CAKERY_TRIAL"].to_s)
    # The mark of what the app puts into calendars.
    def self.links = @links ||= CalendarMark.new(trial.name(CalendarMark::SCHEME))

    # The bakery that this Mac keeps. The parts of the app come together here. `invitations` lets
    # somebody into those of others, or is nil where the app can't share.
    def self.opening(invitations = nil)
      bakeries = Bakeries.new(place) { |membership| icloud(membership) }
      Bakery::Opening.new(OpenBakery.new(bakeries.keeper, sample: Sample.method(:visit), log: Log.new("opening"), bakeries:, invitations:, reminders:, pickups:, search:, fetching: CopyInICloud.method(:at)), reachable: true, presenters: Presenters::Mac.new(links))
    end

    # The way to the help, whose window is where a Memory has it.
    def self.help(memory) = HelpWindow.new(Around.help(read_help), memory, searched: Around.help(read_help))
    def self.read_help = @read_help ||= ReadHelp.new(File.expand_path("../screens/help/mac", __dir__.to_s))

    # What reminds somebody of what is due. macOS shows notifications of an app alone, and ends a
    # program that asks for them with no app around it, such as the one that runs from a clone.
    def self.reminders
      return RemindStaff.new(nil) unless Step::NSBundle.main_bundle.bundle_identifier

      require_relative "../devices/notifications"
      RemindStaff.new(Notifications.new(trial:), Presenters::ElsewherePresenter.new)
    end

    # What keeps the pickups in a calendar. macOS ends an app that asks for the calendars without
    # saying why it would see them, and a program from a clone says nothing.
    def self.pickups
      return KeepPickups.new(nil) unless Step::NSBundle.main_bundle.object_for_info_dictionary_key("NSCalendarsFullAccessUsageDescription")

      require_relative "../devices/pickup_calendars"
      KeepPickups.new(PickupCalendars.new(trial:, links:), Presenters::ElsewherePresenter.new)
    end

    # What has the system's search find the bakery. What a program with no app around it put there
    # would be Ruby's, and choosing it would open nothing.
    def self.search
      return KeepSearch.new unless Step::NSBundle.main_bundle.bundle_identifier

      require_relative "../devices/spotlight"
      return KeepSearch.new unless Spotlight.available?

      require_relative "../screens/macos/search_picture"
      KeepSearch.new(Spotlight.new(Spotlight.index(trial), trial:) { |cake| SearchPicture.png(Presenters::LooksPresenter.new.look(cake)) }, SearchRecord.new(place), Presenters::ElsewherePresenter.new, help: HelpEntries.new(read_help, Presenters::ElsewherePresenter.new))
    end

    # In the user's Library, where a Mac app keeps what it has.
    def self.place
      library = Step::NSFileManager.default_manager.url_for_directory(Step::NSApplicationSupportDirectory, in_domain: Step::NSUserDomainMask, appropriate_for_url: nil, create: true)
      File.join(library&.path.to_s, trial.name(Memory::NAME))
    end

    # Otherwise the menu bar and the Dock say "ruby", since a program with no app around it
    # has no Info.plist. macOS 27.2.1 reads the name for the menu bar from here as the
    # application is made.
    def self.take_name
      Step::NSProcessInfo.process_info.process_name = Office::NAME
      bundle = Step::NSBundle.main_bundle
      info = bundle.info_dictionary #: untyped
      info.set_object(Office::NAME, for_key: "CFBundleName") if bundle.bundle_identifier.nil? && info.responds_to_selector("setObject:forKey:")
    end
  end
end

# Some screens have the titles of their columns as they load.
Bakery::Named.names = Bakery::Presenters::MacNamesPresenter::NAMES
%w[numbers build memory places press safekeeping desk meter entry field text_field message_field text_area choice regulars carrying cake_portrait photo_fields picks order_form card sidebar menus thing_table order_table orders week oven_dials oven_room pantry_room
   recipes_room customers_room dates_room showpieces icon status_item toolbar order_commands main_window ahead help_window office opening].each { |name| require_relative "../screens/macos/#{name}" }

module Bakery
  module MacOS
    DrawnCake.presenting = Presenters::CakePresenter.method(:new)
    Icon.presenter = Presenters::IconPresenter.new
    Menus.presenter = Presenters::MacMenusPresenter.new

    # What somebody sees only once they ask for it, by the file that has it. Ruby loads that then:
    # to make a class of AppKit's another one takes some milliseconds, and the office opens sooner.
    {
      "sheet" => %i[Sheet], "contact_fields" => %i[ContactFields], "pickup_file" => %i[PickupFile], "flavor_sheet" => %i[FlavorSheet RecipeLines RecipeRow], "ingredient_sheet" => %i[IngredientSheet PackageRow], "shelf_sheet" => %i[ShelfSheet],
      "customer_sheet" => %i[CustomerSheet], "showpiece_sheet" => %i[ShowpieceSheet], "one_cake" => %i[OneCake CakeStage], "swiped_pages" => %i[SwipedPages],
      "pieces" => %i[PIECES LEFT_OUT PiecesWindow], "settings" => %i[Settings Panes], "timer_panel" => %i[TimerPanel], "help_panel" => %i[HelpPanel], "help_reader" => %i[HelpReader FindBar], "looked" => %i[Looked], "takers" => %i[TakersTable Takers TakerCommands], "due_panel" => %i[DuePanel], "order_window" => %i[OrderWindow], "new_order_window" => %i[NewOrderWindow],
      "drafting" => %i[Drafting], "paper" => %i[Paper], "sharing_news" => %i[SharingNews SharingPane LookingWindow], "inviting" => %i[Inviting], "together" => %i[Together], "people_pane" => %i[PeoplePane], "reminders_pane" => %i[RemindersPane], "calendar_pane" => %i[CalendarPane], "locked_copies" => %i[LockChoice PasswordQuestion CopyWindow], "cake_view" => %i[CakeView Centered CakeScroll]
    }.each { |file, names| names.each { |name| autoload(name, File.expand_path("../screens/macos/#{file}.rb", __dir__.to_s)) } }
  end
end
