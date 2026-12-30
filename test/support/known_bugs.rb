# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "minitest"

# `bug` in a test class names tests that fail because of an open bug, and says what is wrong.
# Each is skipped before its setup, so that it starts nothing. CAKERY_BUGS=1 runs them.
module KnownBugs
  module Tags
    def bug(wrong, *names) = (@bugs ||= {}).merge!(names.to_h { |name| [name.to_s, wrong] })
    def wrong_with(name) = @bugs&.fetch(name, nil)
  end

  def run
    wrong = self.class.wrong_with(name)
    return super if !wrong || ENV["CAKERY_BUGS"] == "1"

    time_it { capture_exceptions { skip wrong } }
    Minitest::Result.from(self)
  end
end

require "minitest/test"
Minitest::Test.singleton_class.prepend(KnownBugs::Tags)
Minitest::Test.prepend(KnownBugs)
