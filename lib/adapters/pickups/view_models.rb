# frozen_string_literal: true

module Bakery
  module ViewModels
    # All pickups in a calendar of the owner's, for them to turn on: what that is called, what the choice of the calendar and that of
    # a new one are called, what it is for, whether it is `shown` to whoever has this device, whether the app can do it, whether it
    # is `on`, why this device keeps none there, or nil, and what a button does that helps on, or nil: :ask for leave, or
    # :settings of the device. `chosen` is the id of the calendar that the pickups are in on this device, or nil, `calendar` what it is called, or
    # that there is none, and `choices` those to choose among, each an id and what it is called.
    class PickupCalendar < Struct.new(:title, :of_calendar, :of_new, :about, :shown, :possible, :on, :why_not, :way_on, :chosen, :calendar, :choices)
    end
  end
end
