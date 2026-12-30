# frozen_string_literal: true

require_relative "../adapters/customers/mac_presenter"
require_relative "../adapters/customers/phone_presenter"
require_relative "../adapters/customers/view_models"
require_relative "../adapters/formats/calendar_mark"
require_relative "../adapters/pantry/mac_presenter"
require_relative "../adapters/pantry/phone_presenter"
require_relative "../adapters/pantry/view_models"
require_relative "../adapters/staff/icloud_people_presenter"
require_relative "../adapters/staff/icloud_sharing_presenter"

module Bakery
  module Presenters
    # The presenters that every app has that shares through iCloud. Whoever puts an app together hands in those of the
    # app, such as Mac, and one that shares through something else hands in others.
    class ICloud
      # The CalendarMark of the events that the app puts into calendars.
      attr_reader :links

      def initialize(links = CalendarMark.new) = @links = links

      def sharing = @sharing ||= ICloudSharingPresenter.new
      def people = @people ||= ICloudPeoplePresenter.new
    end

    # The presenters of the app on a Mac.
    class Mac < ICloud
      # Each of these is what loads a part of the office, and the view model for the screen.
      def pantry = ViewModels::PantryRoom.new.then { |shown| [MacPantryPresenter.new(shown), shown] }
      def customers = ViewModels::CustomersList.new.then { |shown| [MacCustomersPresenter.new(shown), shown] }
    end

    # The presenters of the app on an iPhone and iPad.
    class Phone < ICloud
      # Each of these is what loads a part of the app, and the view model for the screen.
      def pantry = ViewModels::PantryList.new.then { |shown| [PhonePantryPresenter.new(shown), shown] }
      def customers = ViewModels::CustomersList.new.then { |shown| [PhoneCustomersPresenter.new(shown), shown] }
    end
  end
end
