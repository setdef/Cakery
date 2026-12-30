# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "step"

# What is raised in Ruby code that Objective-C called, where no caller waits for it, goes to
# Step's handler, and the app goes on. A test that doesn't ask would pass. So each test fails
# for whatever reached the handler, unless it takes it, as a test about that exception does.
module NothingUnheard
  RAISED = []

  def self.hear = Step.unhandled_exception_handler = ->(error) { RAISED << error }

  # Has the app do what an act left for its next turns, such as a block for the main thread.
  def self.turn
    3.times { Step.cf_run_loop_run_in_mode(Step::KCFRunLoopDefaultMode, 0, false) }
  end

  # What reached the handler since the last look.
  def self.take = RAISED.slice!(0..)

  module InATest
    def before_setup
      NothingUnheard.hear
      super
    end

    def before_teardown
      super
      NothingUnheard.turn
    end

    # After what the test's teardown closes, too.
    def after_teardown
      super
      NothingUnheard.turn
      raised = NothingUnheard.take
      flunk("raised with nobody to take it:\n#{raised.map { |error| error.full_message(highlight: false) }.join}") unless raised.empty?
    end
  end
end

# Also what is raised before the first test.
NothingUnheard.hear
Minitest::Test.prepend(NothingUnheard::InATest)
