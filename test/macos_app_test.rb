# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "minitest/autorun"
require_relative "own_app"

class MacOSAppTest < Minitest::Test
  APP = OwnApp.new("Check#{Process.pid}")

  # Nobody writes the settings by way of macOS here, which would write them once more after they
  # were deleted.
  def setup = File.write(APP.settings, APP.plist("room" => "Pantry"))
  def teardown = File.delete(APP.settings)

  # Runs main.rb with something in the place of each app that says which one would open.
  def opened(before = "")
    folder = File.expand_path("..", __dir__)
    Watch.capture(RbConfig.ruby, "-W0", "-e", <<~RUBY).first
      require "step"
      #{before}
      module Bakery
        module MacOS; def self.run(**) = print("the office"); end
        module IOS; def self.run = print("the counter"); end
      end
      $LOADED_FEATURES.push(*%w[macos ios].map { |name| File.join(#{File.realpath(folder).dump}, "lib/main", "\#{name}.rb") })
      load #{File.join(folder, "main.rb").dump}
    RUBY
  end

  def test_the_system_that_has_uikit_opens_the_counter
    assert_equal "the office", opened
    assert_equal "the counter", opened('Step.singleton_class.prepend(Module.new { def framework(name) = (super unless name == "UIKit") })')
  end

  def test_an_app_and_a_clone_have_the_same_settings
    script = "print Step::NSBundle.main_bundle.bundle_identifier, ' ', Step::NSUserDefaults.alloc.init_with_suite_name(nil).object_for_key('room'), ' ', Bakery::MacOS::Memory.new(Bakery::MacOS.trial, 'nobody')['room']"

    assert_equal ["  Pantry", "#{APP.identifier} Pantry Pantry"], [APP.said_by_ruby(script), APP.said(script)]
  end
end
