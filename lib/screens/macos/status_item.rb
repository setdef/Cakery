# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # The next pickup, in the menu bar at the top of the screen.
    class StatusItem < Step::NSObject
      attr_reader :item

      # The block gets the order that somebody chooses there.
      def initialize(desk, &chosen)
        super()
        @desk = desk
        @chosen = chosen
        @controller, @shown = desk.house.next_pickups
        @item = Step::NSStatusBar.system_status_bar.status_item_with_length(Step::NSVariableStatusItemLength)
        # Its button is an NSStatusBarButton.
        item.button.image = Build.symbol("birthday.cake", Named[:orders, :cakery])
        item.button.image_position = Step::NSImageLeft
        # Whether it shows is up to whoever uses the Mac, in the settings.
        self.shown = desk.memory["menuBarExtra"] == true
        desk.watch { |what| refresh if what == :orders }
        refresh
      end

      def shown=(shown)
        item.visible = shown
      end

      # Takes it out of the menu bar, for good. The entries of the menu have this as their target, which
      # leads to all of the bakery, and Ruby can't see that nobody has the menu any more.
      def remove
        Step::NSStatusBar.system_status_bar.remove_status_item(item)
        item.menu = nil
      end

      def choose(sender) = @chosen.call(sender.represented_object)

      private

      def refresh
        @controller.look(5)
        waiting = @shown.lines
        words = waiting.map { |line| [line.id, line.pickup, line.customer] }
        return if @words == words

        @words = words
        item.button.title = waiting.first&.time.to_s
        item.menu = Step::NSMenu.alloc.init_with_title(Named[:orders, :next_pickups])
        waiting.each do |line|
          entry = item.menu.add_item_with_title("#{line.pickup}: #{line.customer}", action: :choose, key_equivalent: "")
          entry.target = self
          entry.represented_object = line.id
        end
      end
    end
  end
end
