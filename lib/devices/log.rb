# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "step"

module Bakery
  # Writes to the unified log of a Mac, an iPhone, or an iPad, which Console shows, so that a
  # fault can be looked into after it happened. Anybody who has the device can read it. So what
  # a customer or an order is called is private there, and the log shows `<private>` for it.
  # Only what the code calls `public:` can be read.
  class Log
    SUBSYSTEM = "com.setdef.step.example.bakery"
    # An entry has room for some 1,000 bytes, which this many lines of this many bytes fit in.
    LINES = 8
    WIDTH = 110
    # How many lines of an exception are kept.
    MOST = 40

    # Has whatever ends the app in the log, and each exception that nobody rescued. Ruby prints
    # them to standard error too, which nobody sees of an app that the Finder opened.
    def self.watch
      log = new("faults")
      before = Step.unhandled_exception_handler
      Step.unhandled_exception_handler = lambda do |error|
        log.error(error, public: "Nobody rescued this.")
        before.call(error)
      end
      # Ruby runs the first block last, so one that the app adds and that raises is there too.
      at_exit { log.error($!, public: "An exception ended the app.") unless [NilClass, SystemExit, SignalException].any? { |kind| kind === $! } }
      log
    end

    # The category says which part of the app writes.
    def initialize(category)
      @log = Step.os_log_create(SUBSYSTEM, category)
    end

    # What somebody who looks into a fault wants to know, such as what the app did before.
    def notice(private = nil, public: nil) = write(Step::OS_LOG_TYPE_DEFAULT, private, public)

    # What went wrong. An exception shows its class and its lines, and keeps its message private,
    # since that can have what somebody entered.
    def error(private = nil, public: nil)
      return write(Step::OS_LOG_TYPE_ERROR, private, public) unless private.is_a?(Exception)

      put(private, public)
      cause = private.cause
      while cause
        put(cause, "Caused by")
        cause = cause.cause
      end
    end

    private

    # Whoever writes here has something else to do, such as to go on after a fault, so nothing
    # that can't be read raises.
    def write(type, private, public)
      return Step.os_log_with_type(@log, type, "%{public}@", public.to_s) if private.nil?

      Step.os_log_with_type(@log, type, "%{public}@%{private}@", public ? "#{public} " : "", private.to_s)
    rescue StandardError
      nil
    end

    def put(error, public)
      write(Step::OS_LOG_TYPE_ERROR, message(error), [public, "#{error.class}:"].compact.join(" "))
      lines = error.backtrace || []
      shown = lines.first(MOST).map { |line| place(line) }
      shown << "and #{lines.size - MOST} more lines" if lines.size > MOST
      shown.each_slice(LINES) { |some| write(Step::OS_LOG_TYPE_ERROR, nil, some.join("\n")) }
    end

    def message(error)
      error.message
    rescue StandardError
      ""
    end

    # A line of a backtrace, with the file from its last folder `lib` on, or by its name alone.
    # The path before that can have the name of whoever has the device.
    def place(line)
      line = line.scrub
      rest = line[/:\d+(:in .*)?\z/m].to_s
      path = line.delete_suffix(rest)
      place = "#{path[%r{.*/(lib/.+)\z}m, 1] || File.basename(path)}#{rest}"
      # The end has the file and the line, so a long one loses its beginning.
      place.bytesize > WIDTH ? place.byteslice(-WIDTH, WIDTH).to_s.scrub("") : place
    end
  end
end
