# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "../apple/undo_history"

module Bakery
  module IOS
    C = Step

    # What every screen works with: the bakery, how to undo what somebody did there, and the way
    # from one screen to another.
    class Counter
      # `house` is a House, and `history` the UndoHistory that it tells of each act. `keeping`
      # makes copies and brings them back.
      attr_reader :house, :history, :keeping
      # The Tabs, which show the bakery.
      attr_accessor :tabs

      def initialize(house, history, keeping: nil)
        @house = house
        @history = history
        @keeping = keeping
        house.watch { |what| tabs&.refresh(what) }
        share.first.watch { tabs&.refresh(:sharing) }
        house.reminders.first.when_told { tabs&.show_due }
        house.reminders.first.when_changed { tabs&.refresh(:reminders) }
        house.pickup_calendar.first.when_changed { tabs&.refresh(:reminders) }
        keeping&.when_copies_change { tabs&.refresh(:copies) }
      end

      # The Helping, or nil.
      def help = keeping&.help

      # Lets go of the bakery and its screens, once another one is open. Blocks that UIKit still has
      # hold this.
      def let_go = @house = @history = @keeping = @tabs = nil

      # The bakery that somebody is at work in, as it is now.
      def at_work = Kit.looked(house.at_work)

      # How the bakery is shared, a controller and its view model.
      def share = house.sharing

      def every_minute
        look_at_the_clock
        share.first.look_again
      end

      # Somebody comes back, and can have allowed the calendars meanwhile, or refused them.
      def look_at_the_calendar = house.pickup_calendar.first.come_back

      # Moves on the cakes that are done, and shows the minutes that are left.
      def look_at_the_clock
        house.at_work.first.look_at_the_clock
        tabs.refresh(:oven)
      end
    end
  end
end
