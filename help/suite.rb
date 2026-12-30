# frozen_string_literal: true

require "fileutils"
require_relative "edition"

module BakeryHelp
  # The Markdown that the help is written in, in one folder for all devices.
  class Suite
    # Where it is, and where the app finds what is made of it.
    DOCS = File.expand_path("../docs", __dir__)
    MADE = File.expand_path("../lib/screens/help", __dir__)

    # What is in each file below a folder, by its path there.
    def self.in(folder) = Dir.glob("**/*", base: folder).select { |path| File.file?(File.join(folder, path)) }.to_h { |path| [path, File.binread(File.join(folder, path))] }
    def self.read = new(self.in(DOCS))

    def initialize(files)
      @files = files
      @volumes = Device::ALL.map { |device| Volume.new(files, device) }
    end

    # What is wrong with it, each with its file and line where it has one.
    def faults = (@volumes.flat_map(&:faults) + unseen).uniq

    # The files that the app has of it, by their paths. A device without a page has none.
    def made = @volumes.reject(&:empty?).flat_map { |volume| Edition.new(volume, @files).files.to_a }.to_h.transform_values(&:b)

    # Which files of the app aren't as they are made of the suite now: other, missing, or left over.
    def out_of_date(folder = MADE)
      there = Suite.in(folder)
      now = made
      (there.keys | now.keys).reject { |path| there[path] == now[path] }.sort
    end

    # Puts them in the place of what the app has.
    def write(folder = MADE)
      FileUtils.rm_rf(folder)
      made.each do |path, text|
        file = File.join(folder, path)
        FileUtils.mkdir_p(File.dirname(file))
        File.binwrite(file, text)
      end
    end

    private

    # Such as a page without a heading, or a picture that a page used to have.
    def unseen = (@files.keys - @volumes.flat_map { |volume| volume.pages.keys + volume.pictures }).map { |path| "docs/#{path}: no #{path.end_with?('.md') ? 'device has' : 'page shows'} it" }
  end
end
