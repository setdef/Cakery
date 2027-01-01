# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "json"
require "tempfile"

# Runs the app with the tests in it on each iPhone and iPad that is connected, all at the same time, and takes it off again.
class OnDevices
  # An identifier of its own, so that it never takes the place of the Cakery that is there, with its bakery.
  IDENTIFIER = "com.setdef.step.example.bakery.tests"
  # A test that goes on says so each minute. After this many seconds without a word, the app or the connection is gone.
  SILENCE = 180
  DONE = "The bakery's tests are done"

  # The names of the devices, by their identifiers.
  def self.connected
    list = Tempfile.create("devices") do |file|
      system("xcrun", "devicectl", "list", "devices", "--json-output", file.path, out: File::NULL) or raise "xcrun devicectl can't list the devices"
      JSON.parse(File.read(file.path))
    end
    here = list.dig("result", "devices").select { |one| one.dig("hardwareProperties", "platform") == "iOS" && one.dig("hardwareProperties", "reality") == "physical" && one.dig("connectionProperties", "tunnelState") == "connected" }
    here.to_h { |one| [one.dig("hardwareProperties", "udid"), one.dig("hardwareProperties", "marketingName")] }
  end

  # `app` is the path of the app. `only` is a pattern for the names of the tests, or nil for all.
  def initialize(app, only: nil)
    @app = app
    @only = only
    @speaking = Mutex.new
  end

  # Returns whether all tests passed on every device.
  def run(devices)
    devices.map { |id, name| Thread.new { on(id, name) } }.map(&:value).all?
  end

  private

  def on(id, name)
    return say(name, "The app can't be installed.") && false unless system("xcrun", "devicectl", "device", "install", "app", "--timeout", "180", "--device", id, @app, out: File::NULL)

    passed?(listen(id, name))
  ensure
    system("xcrun", "devicectl", "device", "uninstall", "app", "--device", id, IDENTIFIER, out: File::NULL, err: File::NULL)
  end

  # Passes on what the app says until it is done, ends, or falls silent. Returns the totals, or nil.
  def listen(id, name)
    totals = nil
    environment = @only ? ["--environment-variables", JSON.generate("ONLY" => @only)] : []
    console = IO.popen(["xcrun", "devicectl", "device", "process", "launch", "--console", "--terminate-existing", *environment, "--device", id, IDENTIFIER], err: %i[child out])
    lines(console) do |line|
      say(name, line)
      totals = line if line.match?(/\A\d+ runs, /)
      return totals if line.include?(DONE)
    end
    say(name, "The tests ended, or said nothing for #{SILENCE} s, before they were done.")
    nil
  ensure
    if console
      # The app stays open, and so does this program with it.
      Process.kill(:TERM, console.pid)
      console.close
    end
  end

  # Gives the block each line, until there are no more or nothing comes for too long, also in the middle of a line.
  def lines(console)
    rest = +""
    while console.wait_readable(SILENCE)
      rest << console.readpartial(4096)
      yield rest.slice!(/\A.*\n/).scrub.chomp while rest.include?("\n")
    end
  rescue EOFError
    nil
  end

  # No test at all is a failure too, as with a name that is misspelled.
  def passed?(totals) = !totals.nil? && !totals.start_with?("0 runs") && totals.include?(" 0 failures, 0 errors")

  def say(name, line) = @speaking.synchronize { puts "#{name}: #{line}" } || true
end
