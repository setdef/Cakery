# frozen_string_literal: true

require "fileutils"
require_relative "../bakery/not_kept"
require_relative "journal"
require_relative "long_work"
require_relative "on_the_drive"
require_relative "photos"

module Bakery
  # A copy of the bakery in a folder, which no password locks.
  module PlainCopy
    # How much of the journal is copied at once, in bytes.
    PIECE = 1 << 20

    module_function

    # The LongWork of copying the bakery in a folder as it is now, with the photos that its journal
    # names, into another folder, which is gone again unless all of it is there. A journal only grows, or another
    # takes its place, so the open file goes on having what it had. It goes there last, so that half a copy
    # isn't taken for a whole one.
    def make(home, folder)
      raise NotKept.new(:something_there, folder) if File.exist?(folder)

      LongWork.new do |turns|
        whole = false
        File.open(File.join(home, Journal::NAME), "rb") do |journal|
          size = journal.size
          turns.reached(0)
          names = Photos.names_in_journal(journal, size) { turns.reached(0) }
          photos = Folder.photos(home)
          all = size + sizes(photos, names, turns)
          done = copy_photos(photos, names, folder, turns) { |bytes| turns.reached(bytes.fdiv(all)) }
          Journal.put(File.join(folder, Journal::NAME), syncing: ->(file) { OnTheDrive.sync(file, turns) }) do |file|
            while size.positive? && (bytes = journal.read([PIECE, size].min))
              size -= file.write(bytes)
              turns.reached((done += bytes.bytesize).fdiv(all))
            end
          end
        end
        whole = true
      rescue SystemCallError => e
        raise NotKept.new(:no_copy_made, e.message)
      ensure
        FileUtils.rm_rf(folder) unless whole
      end
    end

    def sizes(photos, names, turns)
      all = 0
      names.each_slice(100) do |some|
        turns.reached(0)
        all += some.sum { |name| photos.size(name) }
      end
      all
    end

    # Calls the block after each with how many bytes there are so far, and gives how many there were. A
    # photo that went meanwhile isn't in the copy.
    def copy_photos(photos, names, folder, turns)
      place = File.join(folder, "Photos")
      FileUtils.mkdir_p(place)
      drive = OnTheDrive.new(turns)
      done = 0
      names.each do |name|
        bytes = photos[name] or next
        drive.write(File.join(place, name), bytes)
        yield done += bytes.bytesize
      end
      drive.settle
      done
    end
  end
end
