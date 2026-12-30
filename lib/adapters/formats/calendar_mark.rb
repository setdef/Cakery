# frozen_string_literal: true

module Bakery
  # The URL of an event, by which the app knows one that is of an order's pickup, in whatever
  # calendar it is by then. A trial's events have a scheme of their own. An app that is packaged with
  # the scheme in its Info.plist opens when somebody chooses the link.
  class CalendarMark
    SCHEME = "com.setdef.step.example.bakery"

    def initialize(scheme = SCHEME) = @scheme = scheme

    # Of an event that somebody put into a calendar themselves.
    def added(order) = "#{@scheme}:pickup/#{order}"
    # Of one that the app keeps there, with the id of the owner's choice of a calendar, and the id
    # of the event, which every device reads alike, whatever it calls the event itself.
    def kept(order, choice, id) = "#{added(order)}?choice=#{choice}&event=#{id}"

    # The order's id, the choice's, and the event's, the last two nil for an event that somebody
    # added. Nil for a URL that isn't the app's mark.
    def read(url)
      mark = url.match(/\A#{Regexp.escape(@scheme)}:pickup\/([^?]+)(?:\?choice=(\w+)&event=(\w+))?\z/)
      mark && [mark[1].to_s, mark[2], mark[3]]
    end
  end
end
