# frozen_string_literal: true

module Bakery
  module Output
    # The pickup of an order, by the order's id: what it takes to find the cake, and when it starts and ends
    # on the bakery's clock.
    class Pickup < Data.define(:order, :found, :starts, :ends)
    end

    # How it stands with all pickups in a calendar of the owner's: whether whoever has this device is the `owner`, whether the app
    # can do it here at all, whether it is `on`, whether somebody `refused` it, or was never asked, the `state` of KeepPickups, the Calendar that the pickups are in on this device, or nil, and each of the
    # `calendars` to choose among.
    class PickupCalendar < Data.define(:owner, :possible, :on, :refused, :unasked, :state, :calendar, :calendars)
    end

    # A calendar of this device, by its id, with the account that it is of.
    class Calendar < Data.define(:id, :title, :account)
    end
  end
end
