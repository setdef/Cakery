# frozen_string_literal: true

require_relative "journal"

module Bakery
  # Writes many files in a LongWork, and has the drive write what is in its memory now and then, since
  # nobody can say how far it is with all of it at the end.
  class OnTheDrive
    # In bytes.
    STEP = 1 << 26

    # Has the drive write what a file has so far, on a handle that stays open when the file is closed.
    def self.sync(file, turns)
      file.flush
      copy = file.dup
      turns.elsewhere do
        Journal.sync(copy)
      ensure
        copy.close
      end
    end

    def initialize(turns)
      @turns = turns
      @paths = []
      @bytes = 0
    end

    def write(path, bytes)
      File.binwrite(path, bytes)
      add(path, bytes.bytesize)
    end

    # Notes a file that somebody has written, with so many bytes.
    def add(path, bytes)
      @paths << path
      settle if (@bytes += bytes) >= STEP
    end

    # Waits until all of them are there.
    def settle
      paths = @paths
      @paths = []
      @bytes = 0
      @turns.elsewhere { paths.each { |path| File.open(path, "rb", &:fsync) } } if paths.any?
    end
  end
end
