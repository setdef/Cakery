# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # What somebody hears of on this Mac while the office is closed. It is theirs to choose, also
    # for somebody who may only look at the bakery.
    class RemindersPane < Step::NSObject
      attr_reader :view, :cakes, :pickups, :ahead

      # `reminders` are what House#reminders gives. The block is called once the pane has
      # another height.
      def initialize(reminders, &changed)
        super()
        @controller, @reminders = reminders
        @changed = changed
        now = look
        @cakes = switch(now.of_cakes)
        @pickups = switch(now.of_pickups)
        how_long = now.ahead
        @ahead = NumberField.numbered(width: 60, says: "#{how_long.caption}, #{how_long.unit}")
        @entry = Entry.new(ahead, now: -> { look.ahead }, show: ->(field, now) { field.number = now.value }, change: ->(field) { @controller.ahead(field.number) })
        @why_not = Build.explanation("", 400)
        form = Build.form({ now.of_cakes => cakes, now.of_pickups => pickups, how_long.caption => Build.row(ahead, Build.label(how_long.unit)) })
        @view = Build.column(form, @why_not, Build.explanation(now.about, 400), spacing: 16)
        @controller.when_changed { show }
        show
      end

      # Until macOS has said that it lets the app, the switch stays off.
      def choose(sender)
        wanted = sender.state == Step::NSControlStateValueOn
        sender.equal?(cakes) ? @controller.cakes(wanted) : @controller.pickups(wanted)
        show
      end

      def show
        look
        { cakes => @reminders.cakes, pickups => @reminders.pickups }.each { |switch, on| switch.state = on ? Step::NSControlStateValueOn : Step::NSControlStateValueOff }
        [cakes, pickups].each { |switch| switch.enabled = @reminders.possible }
        ahead.enabled = @reminders.pickups
        @entry.refresh
        @why_not.string_value = @reminders.why_not.to_s
        @why_not.hidden = @reminders.why_not.nil?
        @changed.call
      end

      private

      def look
        @controller.look
        @reminders
      end

      def switch(says)
        Step::NSSwitch.new.tap do |switch|
          switch.accessibility_label = says
          switch.target = self
          switch.action = :choose
        end
      end
    end
  end
end
