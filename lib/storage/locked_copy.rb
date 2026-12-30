# frozen_string_literal: true

require "fileutils"
require_relative "../bakery/opening/boundary"
require_relative "../bakery/not_kept"
require_relative "age"
require_relative "journal"
require_relative "long_work"
require_relative "on_the_drive"
require_relative "photos"

module Bakery
  # A copy of the bakery in one file that a password locks. In it is a tar archive with the folder of
  # an ordinary copy, so that `age` and `tar` open it without this app.
  module LockedCopy
    # The folder in the archive, and what of an archive belongs into a copy. Anything else in it is
    # left alone, so a name in a file from somebody else leads nowhere. A drive can take a photo's name
    # in capitals for that of another photo.
    FOLDER = "Bakery"
    BELONGS = %r{(?:\A|/)(#{Regexp.escape(Journal::NAME)}|Photos/[0-9a-f]{64})\z}
    # How much is read or written at once, in bytes.
    PIECE = 1 << 18
    # The sizes that an archive is filled up to.
    LEAST = 1 << 20
    STEP = OnTheDrive::STEP
    # What reads and writes archives. RubyGems comes with Ruby, and a Ruby can lack it.
    ARCHIVES = "rubygems/package"

    module_function

    # Whether this Ruby can lock one and open one.
    def possible? = Age.possible? && !$LOAD_PATH.resolve_feature_path(ARCHIVES).nil?

    # It takes some time, so it is done once somebody locks or opens one. A Ruby that began without
    # RubyGems has it only then, and what writes an archive needs all of it.
    def load_archives = ["rubygems", ARCHIVES].each { |name| require name }

    # Whether a file is one, as far as that shows without its password. One that can't be read may be,
    # and `unlock` says why it can't.
    def here?(path)
      File.file?(path) && File.open(path, "rb") { |file| Age.age?(file) }
    rescue SystemCallError
      true
    end

    # What so many bytes are filled up to, so that the file's size says little of what is in it: the
    # next power of two, and above 64 MB the next 64, where photos are most of it.
    def step(size) = size > STEP ? (size.to_f / STEP).ceil * STEP : [LEAST, 1 << (size - 1).bit_length].max

    # The LongWork of locking the bakery in a folder as it is now, with the photos that its journal
    # names. A journal only grows, or another takes its place, so the open file goes on having what it had.
    def lock(home, path, password, factor: Age::FACTOR)
      LongWork.new do |turns|
        File.open(File.join(home, Journal::NAME), "rb") do |journal|
          size = journal.size
          turns.reached(0)
          names = Photos.names_in_journal(journal, size) { turns.reached(0) }
          syncing = ->(file) { OnTheDrive.sync(file, turns) }
          Journal.put(path, syncing:) do |file|
            Age.lock(file, same(password), factor:, wait: -> { turns.wait }) do |out|
              archive(out, turns, Folder.photos(home), names, journal, size) { syncing.call(file) }
            end
          end
        end
      rescue SystemCallError => e
        raise NotKept.new(:no_copy_made, e.message)
      end
    end

    # Puts what is in a file into a folder, where it is an ordinary copy, with the Turns of a LongWork.
    # Returns the folder. When it raises, or somebody stops the work, whoever called it deletes what is
    # there.
    def unlock(path, password, folder, turns)
      turns.reached(0)
      File.open(path, "rb") do |file|
        contents = Age.open(file, same(password), wait: -> { turns.wait })
        unpack(contents, folder, OnTheDrive.new(turns)) { turns.reached(file.pos.fdiv(file.size)) }
      end
      folder
    end

    # Two keyboards can give one letter in two ways.
    def same(password) = password.unicode_normalize(:nfc)

    # The journal goes last, as in an ordinary copy. The block has the drive write what there is, now
    # and then, since nobody can say how far it is with all of it at the end.
    def archive(out, turns, photos, names, journal, size, &)
      load_archives
      # Each file in an archive takes up to 1 KB more than what is in it.
      sizes = names.each_slice(100).sum do |some|
        turns.reached(0)
        some.sum { |name| photos.size(name) + 1024 }
      end
      whole = step(size + sizes)
      written = now_and_then(&)
      piece = lambda do
        turns.reached(out.pos.fdiv(whole))
        written.call(out.pos)
      end
      Gem::Package::TarWriter.new(out) do |tar|
        names.each do |name|
          bytes = photos[name] or next
          tar.add_file_simple("#{FOLDER}/Photos/#{name}", 0o600, bytes.bytesize) { |file| file.write(bytes) }
          piece.call
        end
        tar.add_file_simple("#{FOLDER}/#{Journal::NAME}", 0o600, size) do |file|
          while size.positive? && (bytes = journal.read([PIECE, size].min))
            size -= file.write(bytes)
            piece.call
          end
        end
      end
      # An archive ends with zeros, and `tar` passes over any number of them.
      whole = step(out.pos)
      while out.pos < whole
        out.write("\0" * [PIECE, whole - out.pos].min)
        piece.call
      end
    end

    # Calls the block each time that so many bytes more were written.
    def now_and_then
      last = 0
      lambda do |place|
        next if place - last < STEP

        last = place
        yield
      end
    end

    # Calls the block after each piece.
    def unpack(contents, folder, drive, &)
      load_archives
      strange = false
      begin
        Gem::Package::TarReader.new(contents).each do |entry|
          path = take_out(entry, folder, &)
          drive.add(path, File.size(path)) if path
          yield
        end
      rescue Gem::Package::Error, EOFError
        strange = true
      end
      # Only the very end shows whether all of it is there.
      yield while contents.read(PIECE)
      raise CannotOpen, :no_copy_in_file if strange || !Folder.here?(folder)

      drive.settle
    end

    # Writes a file of the archive into the folder. Returns its path, or nil for one that has no place
    # there.
    def take_out(entry, folder, &)
      # Another program can have written a name that isn't text.
      name = entry.full_name.b[BELONGS, 1] or return pass_over(entry, &)

      path = File.join(folder, name)
      FileUtils.mkdir_p(File.dirname(path))
      File.open(path, "wb") do |file|
        while (bytes = entry.read(PIECE))
          file << bytes
          yield
        end
      end
      path
    end

    # Reads a file of the archive and keeps nothing of it. RubyGems does so by itself, but all at once.
    def pass_over(entry)
      yield while entry.read(PIECE)
    end
  end
end
