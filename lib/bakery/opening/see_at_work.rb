# frozen_string_literal: true

require_relative "output"

module Bakery
  # Somebody is at work in the bakery that is open: what they have to know of it, whatever they look at.
  class SeeAtWork
    # `orders`, `flavors`, and `settings` are the repositories. `permission` answers `may_change?`, `coming` says whether more of the bakery is on
    # its way from another device, and `output` answers _AtWorkOutput.
    def initialize(orders:, flavors:, settings:, permission:, coming:, output:)
      @orders = orders
      @flavors = flavors
      @settings = settings
      @permission = permission
      @coming = coming
      @output = output
    end

    def look = @output.at_work(Output::AtWork.new(name: @settings.name, may_change: @permission.may_change?, changed_order: @orders.changed_last))

    # Somebody is about to begin an order, or a showpiece. Tells `output` whether they can, which takes a flavor. A cake that is `like` another,
    # as that of an order or a showpiece, has the flavors of that.
    def look_for_draft(like: false)
      like || @flavors.all.any? ? @output.ready_for_draft : @output.lacks_flavors(may_change: @permission.may_change?, coming: @coming.call)
    end
  end
end
