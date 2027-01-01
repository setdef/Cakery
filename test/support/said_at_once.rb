# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "minitest"

# For tests in an app on a device, whose console is all that whoever runs them sees: each says its name as it begins and its
# failures as they come, and one that takes long says where it is. Minitest alone would say all that at the end, and nothing of a
# test that hangs. ONLY has a pattern for the names of the tests to run.
module SaidAtOnce
  # Seconds between two words of a test that takes long, and after which it counts as one that hangs.
  SLOW = 60
  LONGEST = 600

  class << self
    attr_accessor :test, :since

    def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)

    # Ruby's lines, each from the app's folder on, without those of Minitest.
    def lines(trace) = Array(trace).grep_v(/minitest/).map { |line| line[%r{(?<=/app/|/gems/)[^/]+/.*}] || line }.first(15).join("\n")

    def watch(main)
      Thread.new do
        loop do
          sleep SLOW
          took = test ? now - since : 0
          next if took < SLOW

          puts "SLOW #{test}, after #{took.round} s\n#{lines(main.backtrace)}"
          next if took < LONGEST

          puts "HANGS #{test}"
          exit!(1)
        end
      end
    end
  end

  module InATest
    def run
      SaidAtOnce.since = SaidAtOnce.now
      SaidAtOnce.test = name
      puts "BEGINS #{name}"
      super.tap do |result|
        SaidAtOnce.test = nil
        result.failures.each { |failure| puts "#{failure.result_label.upcase} #{name}\n#{failure.message}\n#{SaidAtOnce.lines((failure.respond_to?(:error) ? failure.error : failure).backtrace)}" }
      end
    end
  end

  module OnlySome
    def runnable_methods = super.grep(Regexp.new(ENV.fetch("ONLY", "")))
  end
end

$stdout.sync = true
Minitest::Test.prepend(SaidAtOnce::InATest)
Minitest::Test.singleton_class.prepend(SaidAtOnce::OnlySome)
SaidAtOnce.watch(Thread.current)
