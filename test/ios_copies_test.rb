# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

# The order of what happens as an iPhone brings a copy back. Only an app has UIKit, so what stands here
# for the little of it that this takes keeps what UIKit is given to call, and the test calls it.
require "minitest/autorun"
require_relative "support/known_bugs"
require_relative "../lib/main/core"

module Bakery
  module IOS
    # UIKit, of which anything answers any message.
    class Anything < BasicObject
      def method_missing(*) = self
      def respond_to_missing?(*) = true
    end

    module C
      class NSObject
        def self.adopt(*) = nil
      end

      # Keeps the block of each timer.
      module NSTimer
        BLOCKS = [] #: Array[Proc]
        def self.scheduled_timer_with_time_interval(_seconds, repeats:, &block) = (BLOCKS << block) && Anything.new
      end

      UIModalPresentationFullScreen = 0
      UIContentUnavailableConfiguration = UIButtonConfiguration = NSProgress = Anything.new
    end

    module Kit
      def self.page(*) = Anything.new
      def self.action(*, &block) = block
    end

    module Opening
      SOON = 0.1
    end
  end
end

$LOADED_FEATURES << File.expand_path("../lib/screens/ios/field.rb", __dir__)
require_relative "../lib/screens/ios/copies"
require_relative "../lib/adapters/common/phone_names_presenter"

Bakery::Named.names = Bakery::Presenters::PhoneNamesPresenter::NAMES

class IOSCopiesTest < Minitest::Test
  # The screen that nothing covers. UIKit calls the block once the page has come.
  class Front
    attr_reader :arrive

    def present_view_controller(page, animated:, completion:) = (@page, @arrive = page, completion)
  end

  # A copy that isn't back within the moment that nobody notices.
  class Opening
    def door = [self, Bakery::ViewModels::Opening.new]
    def ask_password(_path) = nil
    def fetch(_path) = nil

    def bring_back(_path)
      work = Bakery::CopyUnderWay.new(->(error) { raise error }) { Bakery::LongWork.new { |turns| loop { turns.reached(0.5) } } }
      Bakery::Around.copy(work, :bringing_back)
    end
  end

  # Stops the copy while its page is still on its way in, as the block that it gets does.
  class Stopping < Bakery::IOS::BringingBack
    attr_reader :stop_button

    private

    def configure(_page)
      look = Look.new(Bakery::IOS::Anything.new)
      yield look
      @stop_button ||= look.button_properties.primary_action
    end

    Look = Struct.new(:button_properties, :button, :secondary_text) do
      def button_properties = @properties ||= Struct.new(:primary_action).new
    end

    def close(_page) = yield
  end

  bug "Stop on an iPhone, while the page of a copy is still on its way in, is followed by the bakery opening anew",
      :test_whoever_stops_while_the_page_is_on_its_way_in_hears_of_no_copy_that_came_back
  def test_whoever_stops_while_the_page_is_on_its_way_in_hears_of_no_copy_that_came_back
    front = Front.new
    screen = Stopping.new(Opening.new, -> { front })
    heard = []
    screen.start("Copy") { |back, _notice| heard << back }
    screen.stop_button.call
    front.arrive.call
    timers = Bakery::IOS::C::NSTimer::BLOCKS
    timers.shift.call(Bakery::IOS::Anything.new) until timers.empty?

    assert_equal [false], heard
  end
end
