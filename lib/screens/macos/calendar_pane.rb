# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # All pickups in a calendar, in the settings, for the owner: the switch, the calendar, and what
    # stands in the way on this Mac.
    class CalendarPane < Step::NSObject
      attr_reader :view, :switch, :calendars, :why_not, :button

      # `calendar` is what House#pickup_calendar gives. The block is called once the pane has
      # another height.
      def initialize(calendar, &changed)
        super()
        @controller, @calendar = calendar
        @controller.look
        @changed = changed
        @switch = Step::NSSwitch.new
        switch.accessibility_label = @calendar.title
        switch.target = self
        switch.action = :turn
        @calendars = Step::NSPopUpButton.new
        calendars.accessibility_label = @calendar.of_calendar
        calendars.target = self
        calendars.action = :choose
        @why_not = Build.explanation("", 400)
        @button = Build.button(Named[:settings, :allow_calendars], self, :allow)
        form = Build.form({ @calendar.title => switch, @calendar.of_calendar => calendars })
        @view = Build.column(form, why_not, button, Build.explanation(@calendar.about, 400), spacing: 16)
        @controller.when_changed { show }
        show
      end

      # The switch stays on while somebody has yet to choose a calendar.
      def turn(sender)
        @choosing = sender.state == Step::NSControlStateValueOn
        @choosing ? @controller.turn_on { show } : @controller.turn_off
        show
      end

      # The item after the calendars makes one.
      def choose(sender)
        id = sender.selected_item.represented_object
        id ? @controller.choose(id.to_s) : @controller.make
        @choosing = false
        show
      end

      def allow(_sender) = @controller.allow

      def show
        @controller.look
        # Nothing is left to choose once somebody has said no.
        @choosing = false if @calendar.way_on == :settings
        on = @calendar.on || @choosing
        switch.state = on ? Step::NSControlStateValueOn : Step::NSControlStateValueOff
        switch.enabled = @calendar.possible
        show_calendars
        calendars.enabled = on && @calendar.possible
        say(@calendar.why_not)
        # A Mac has no documented way to open System Settings there, so the words say where that is.
        button.hidden = @calendar.way_on != :ask
        @changed.call
      end

      private

      def say(text)
        why_not.string_value = text.to_s
        why_not.hidden = text.nil?
      end

      def show_calendars
        calendars.remove_all_items
        calendars.add_item_with_title(Named[:settings, :choose])
        @calendar.choices.each { |id, label| add(label, id) }
        items.add_item(Step::NSMenuItem.separator_item)
        add(@calendar.of_new, nil)
        chosen = @calendar.chosen
        calendars.select_item_at_index(chosen ? calendars.index_of_item_with_represented_object(chosen) : 0)
      end

      def add(title, id)
        item = Step::NSMenuItem.alloc.init_with_title(title, action: nil, key_equivalent: "")
        item.represented_object = id
        items.add_item(item)
      end

      # A pop-up button has a menu from the start.
      def items = calendars.menu #: Step::NSMenu
    end
  end
end
