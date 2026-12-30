# frozen_string_literal: true

require "json"
require_relative "journal"

module Bakery
  # What the app has put into the system's search of this device, for KeepSearch. It is beside the
  # bakeries and in none, so it is still there to say what one of them left once that is gone, and
  # no copy of a bakery has it.
  #
  # It is a file that is only added to, with a line for each time, so that writing one takes no
  # longer in a bakery with years of orders.
  class SearchRecord
    NAME = "Search.jsonl"
    # How many steps a line has at most, when the file is written anew.
    LINE = 1000

    def initialize(folder) = @path = File.join(folder, NAME)

    # Its lines. A last one that was cut short is taken away.
    def read
      return [] unless File.exist?(@path)

      lines = File.readlines(@path, encoding: "UTF-8")
      cut_short = lines.pop unless lines.last.to_s.end_with?("\n")
      File.truncate(@path, File.size(@path) - cut_short.bytesize) if cut_short
      lines
    end

    # Returns whether it was written. A `durable` one waits until the drive has it, which takes a
    # while. Any other outlasts the end of the app all the same.
    def append(steps, durable:)
      File.open(@path, "ab") do |file|
        file << line(steps)
        Journal.sync(file) if durable
      end
      true
    rescue SystemCallError
      false
    end

    def rewrite(steps)
      Journal.write_file(@path, steps.each_slice(LINE).map { |some| line(some) })
      true
    rescue SystemCallError
      false
    end

    private

    def line(steps) = "#{JSON.generate(steps)}\n"
  end
end
