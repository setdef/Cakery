# frozen_string_literal: true

require "fileutils"
require_relative "journal"

module Bakery
  # What this device knows to be in iCloud, in a folder beside the journal. It is never
  # ahead of iCloud and the journal, so what a fault takes from it is only shared again.
  class Ledger
    FOLDER = "Sharing"
    NOTES = "Notes"
    PLACE = "Place"

    # The place goes first: without the notes, it would have iCloud pass over what this
    # device never got.
    def self.forget(path)
      folder = File.join(path, FOLDER)
      [PLACE, NOTES].map { |name| File.join(folder, name) }.each { |file| File.delete(file) if File.exist?(file) }
      FileUtils.rm_rf(folder)
    end

    # `path` is the bakery's folder.
    def initialize(path)
      @folder = File.join(path, FOLDER)
      # A line that was cut short has no end, or has the next one after it, and so more words.
      lines = File.exist?(notes_file) ? File.readlines(notes_file, mode: "rb") : [] #: Array[String]
      @notes = lines.select { |line| line.end_with?("\n") }.map(&:split).select { |words| words.size == 2 }.to_h
    end

    def [](name) = @notes[name]

    # Writes down words, each under a name.
    def note(notes)
      return if notes.empty?

      FileUtils.mkdir_p(@folder)
      File.write(notes_file, notes.map { |name, word| "#{name} #{word}\n" }.join, mode: "a")
      @notes.merge!(notes)
    end

    # Where the last fetch from iCloud ended, as bytes, or nil. Keep it only once the journal
    # has all that came before: what an app hasn't kept by then, it never gets again.
    def place = (File.binread(place_file) if File.exist?(place_file))
    def place=(bytes)
      Journal.write_file(place_file, [bytes])
    end

    private

    def notes_file = File.join(@folder, NOTES)
    def place_file = File.join(@folder, PLACE)
  end
end
