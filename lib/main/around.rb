# frozen_string_literal: true

require_relative "../adapters/help/controller"
require_relative "../adapters/opening/controller"
require_relative "../adapters/pickups/controller"
require_relative "../adapters/search/controller"
require_relative "../adapters/staff/controller"
require_relative "../adapters/help/presenter"
require_relative "../adapters/opening/copy_presenter"
require_relative "../adapters/opening/password_presenter"
require_relative "../adapters/opening/settings_presenter"
require_relative "../adapters/pickups/presenter"
require_relative "../adapters/search/presenter"
require_relative "../adapters/staff/people_presenter"
require_relative "../adapters/staff/reminders_presenter"
require_relative "../adapters/staff/sharing_presenter"
require_relative "../adapters/formats/calendar_mark"
require_relative "../bakery/help/see_help"
require_relative "../bakery/opening/lock_copy"
require_relative "../bakery/opening/see_settings"
require_relative "../bakery/opening/wait_for_copy"
require_relative "../bakery/pickups/see_pickup_calendar"
require_relative "../bakery/search/see_search"
require_relative "../bakery/staff/see_people"
require_relative "../bakery/staff/see_reminders"
require_relative "../bakery/staff/see_sharing"

module Bakery
  # Puts together what a device has around the bakery, some of it before one is open: the help, what it reminds somebody of, and what
  # its search finds. Each method gives a controller and its view model, for one screen.
  module Around
    module_function

    # The help, of a ReadHelp.
    def help(read) = ViewModels::Help.new.then { |shown| [Controllers::Help.new(SeeHelp.new(read, Presenters::HelpPresenter.new(shown))), shown] }
    # How the bakery works, of a SetUpShop and a DeleteSample.
    def settings(set_up, sample) = ViewModels::Settings.new.then { |shown| [Controllers::Settings.new(SeeSettings.new(set_up, sample, Presenters::SettingsPresenter.new(shown)), set_up, sample), shown] }
    # Of a RemindStaff. `links` is the CalendarMark of the events that the app puts into calendars.
    def reminders(staff, shared: false, links: CalendarMark.new) = ViewModels::Reminders.new.then { |shown| [Controllers::Reminders.new(SeeReminders.new(staff, Presenters::RemindersPresenter.new(shown), shared:), staff, links), shown] }
    # Of a KeepPickups.
    def pickup_calendar(pickups) = ViewModels::PickupCalendar.new.then { |shown| [Controllers::PickupCalendar.new(SeePickupCalendar.new(pickups, Presenters::PickupCalendarPresenter.new(shown)), pickups), shown] }
    # Of a KeepSearch.
    def search(search) = ViewModels::SystemSearch.new.then { |shown| [Controllers::SystemSearch.new(SeeSearch.new(search, Presenters::SearchPresenter.new(shown)), search), shown] }

    # How the bakery is shared, of a ShareBakery, and who works there, of a WorkTogether. `presenters` are those of the app, since they
    # name what it shares through.
    def sharing(share, presenters) = ViewModels::Sharing.new.then { |shown| [Controllers::Sharing.new(SeeSharing.new(share, Presenters::SharingPresenter.new(shown, presenters.sharing)), share), shown] }
    def people(together, presenters) = ViewModels::People.new.then { |shown| [Controllers::People.new(SeePeople.new(together, Presenters::PeoplePresenter.new(shown, presenters.people)), together), shown] }

    # A copy that is on its way, of a CopyUnderWay, by the kind of that, and what somebody fills in for one with a password, of an
    # OpenBakery. The third thing of that is what locks a copy at a path, and gives the copy on its way.
    def copy(work, kind, locked: false) = ViewModels::Copy.new.then { |shown| [Controllers::CopyOnItsWay.new(WaitForCopy.new(work, kind, Presenters::CopyPresenter.new(shown), locked:)), shown] }
    def new_password(bakery)
      shown = ViewModels::NewPassword.new
      lock = LockCopy.new(bakery, Presenters::PasswordPresenter.new(shown))
      [Controllers::NewPassword.new(lock), shown, ->(path) { copy(lock.call(path), :locking, locked: true) }]
    end
  end
end
