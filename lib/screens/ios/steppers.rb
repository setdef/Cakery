# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "counter"

module Bakery
  module IOS
    # The steppers of the sheets. UIKit never lets go of one, not even in Objective-C alone (iPadOS 27.2.1),
    # and each takes a tenth of a megabyte or more. So a sheet gets those that an earlier one gave back.
    module Steppers
      # Every one that was made.
      MADE = []

      # One that nothing has, as if it were new. It has to go into a view before the next is taken.
      def self.take(lowest, highest, step: 1.0)
        stepper = MADE.find { |one| one.superview.nil? } || C::UIStepper.new.tap { |one| MADE << one }
        forget(stepper)
        stepper.minimum_value = lowest
        stepper.maximum_value = highest
        stepper.step_value = step
        stepper
      end

      # Takes those in the rows of a sheet out of them, once nobody sees these any more. The views of a
      # sheet go only when Ruby collects, and whoever opens the next one before that would have more made.
      def self.give_back(rows)
        MADE.each { |stepper| stepper.remove_from_superview if stepper.superview && rows.any? { |row| stepper.descendant_of_view?(row.cell) } }
      end

      # Takes away what the sheet before had it do.
      def self.forget(stepper)
        done = []
        stepper.enumerate_event_handlers { |action, _target, _selector, events, _stop| done << [action, events] if action }
        done.each { |action, events| stepper.remove_action(action, for_control_events: events) }
        stepper.enabled = true
        stepper.alpha = 1.0
      end
    end
  end
end
