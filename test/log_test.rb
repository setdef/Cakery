# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

# What the app writes to Apple's log, as the log shows it to whoever may not see private data.
# It opens no window.
require "minitest/autorun"
require "tmpdir"
require "step"
require_relative "own_app"
require_relative "../lib/main/core"
require_relative "../lib/devices/log"
require_relative "../lib/storage/icloud/cloud"
require_relative "nothing_unheard"

class LogTest < Minitest::Test
  # Keeps what goes to the log, as the log shows it, in SAID. Only an administrator's account
  # may read the log itself.
  RECORD = <<~'RUBY'
    SAID = []
    Step.singleton_class.prepend(Module.new do
      def os_log_with_type(_log, _type, format, *texts)
        SAID << format.gsub(/%\{(\w+)\}@/) { texts.shift.then { |text| $1 == "public" ? text : "<private>" } }
        super
      end
    end)
  RUBY
  eval(RECORD)

  # Raises as the app would in a file of somebody's, whose folder has their name.
  def fault
    eval(<<~'CODE', binding, "/Users/ada/Ada Vale/oven.rb", 1)
      def bake = {}.fetch("Ada Vale")
      begin
        bake
      rescue KeyError
        raise "Ada Vale has no cake"
      end
    CODE
  rescue RuntimeError => e
    e
  end

  def test_what_is_private_and_what_anybody_may_read
    log = Bakery::Log.new("tests")
    SAID.clear
    log.notice("Ada Vale")
    log.notice("Ada Vale", public: "An order was taken.")
    log.error(public: "100% of %@")
    log.error(fault, public: "An order wasn’t saved.")
    long = fault.tap { |error| error.set_backtrace(Array.new(100) { |i| "/Users/ada/bakery/lib/bakery/#{'kitchen/' * 20}oven.rb:#{i}:in 'Oven#/'" }) }
    log.error(long)
    texts = SAID.dup
    saved, caused = ["An order wasn’t saved. RuntimeError: <private>", "Caused by KeyError: <private>"].map { |text| texts.index(text) }

    assert_equal ["<private>", "An order was taken. <private>", "100% of %@"], texts.first(3)
    assert_match(/\Aoven\.rb:5:in 'LogTest#fault'\n/, texts[saved + 1])
    assert_match(/\Aoven\.rb:1:in 'Hash#fetch'\noven\.rb:1:in '.*bake'\n/, texts[caused + 1])
    assert_match(/^log_test\.rb:\d+:in 'LogTest#test_what_is_private/, texts[saved + 1])
    assert_match(/\A[^<]*kitchen\/oven\.rb:0:in 'Oven#\/'\n/, texts[texts.index("RuntimeError: <private>") + 1])
    refute_match(/ada|vale|Users/i, texts.join)
    refute_match(/<…>|decode/, texts.join)
    assert_includes texts.join, "and 60 more lines"
  end

  def test_nothing_that_it_is_given_raises
    unreadable = Class.new(StandardError) { def message = raise("no message") }.new
    silent = Object.new.tap { |object| def object.to_s = raise("no text") }

    log = Bakery::Log.new("tests")

    assert_equal([nil] * 3, [log.error(unreadable), log.error(silent), log.notice(nil)])
  end

  # Runs main.rb with a fault in the place of the app, and gives what went to the log. Ruby runs
  # the first block that it is given last.
  def ended(fault)
    main = File.expand_path("../main.rb", __dir__)
    app = File.realpath(File.expand_path("../lib/main/macos.rb", __dir__))
    script = <<~RUBY
      #{RECORD}
      at_exit { $stdout.puts(SAID) || $stdout.flush }
      module Bakery; module MacOS; def self.run(**) = (#{fault}); end; end
      $LOADED_FEATURES << #{app.dump}
      $stderr.reopen(File::NULL)
      load #{main.dump}
    RUBY
    OwnApp.new("Check").said_by_ruby(script)
  end

  def test_whatever_ends_the_app_is_there
    assert_match(/\AAn exception ended the app\. KeyError: <private>\n-e:\d+:in 'Hash#fetch'\n-e:\d+:in 'Bakery::MacOS\.run'\nmain\.rb:/, ended("{}.fetch('Ada Vale')"))
    assert_match(/\ANobody rescued this\. RuntimeError: <private>\n/, ended("Step::NSRunLoop.current_run_loop.perform_block { raise 'Ada Vale' }; Step.cf_run_loop_run_in_mode(Step::KCFRunLoopDefaultMode, 0.2, false)"))
    assert_equal "", ended("exit 1")
  end

  # What iCloud brings can have what somebody entered on another device. It asks iCloud for nothing.
  def test_what_stops_the_sharing_is_there_and_nowhere_else
    engine = Object.new.tap { |one| def one.state = raise(KeyError, "Ada Vale") }
    sharing = Struct.new(:told) { def failed(error) = self.told = error.class }.new
    courier = Bakery::Cloud::Courier.new(sharing, nil, nil, nil)
    SAID.clear
    _, printed = capture_io { courier.sync_engine(engine, next_record_zone_change_batch_for_context: true) }

    assert_equal [KeyError, "The sharing stopped. KeyError: <private>", ""], [sharing.told, SAID.first, printed]
  end

  # Remembers what it is told, in the place of the log.
  Told = Struct.new(:said) do
    def error(what, public:) = said << [what.class, public]
  end

  def test_whatever_keeps_the_bakery_from_opening_is_there
    faults = [Bakery::NotUnderstood.new, Bakery::CannotOpen.new(:copy_not_opened, "Ada Vale"), Errno::EACCES.new, ArgumentError.new("Ada Vale")]
    told = Told.new([])
    faults.each do |fault|
      keeper = Object.new.tap { |one| one.define_singleton_method(:records) { raise fault } }
      capture_io { Bakery::OpenBakery.new(keeper, sample: nil, log: told).open }
    end

    assert_equal faults.map { |fault| [fault.class, "The bakery can’t open."] }, told.said
  end
end
