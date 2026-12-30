# frozen_string_literal: true

require "fileutils"
require_relative "../bakery/not_kept"
require_relative "book"
require_relative "checkpoint"
require_relative "ledger"
require_relative "locked_copy"
require_relative "on_the_drive"
require_relative "photos"
require_relative "sense"

module Bakery
  # A copy that takes the place of the bakery in a folder. All that takes long is got ready in a
  # folder beside the bakery, which stays as it is meanwhile, and can be open. One step at the end
  # puts the copy's journal in the place of the bakery's.
  class ComingBack
    FOLDER = "Copy Coming Back"
    # The file that is there once nothing is missing.
    READY = "Ready"
    # So many bytes of photos take as long as one of the journal.
    WEIGHT = 25
    # So many changes are read at once, which takes a few milliseconds.
    PIECE = 200

    # Finishes what the end of the program or a fault left of one, for whoever has the bakery's
    # journal open, or knows that nobody has. A copy that somebody is bringing back just now stays.
    def self.settle(path)
      folder = File.join(path, FOLDER)
      File.open(folder) { |held| finish(path, held) if hold(held) } if Dir.exist?(folder)
    end

    # Whether nobody else is at work in the folder of a copy. The system lets go of it when the program
    # ends. The bakery's journal can't say it, since nobody has a damaged one open.
    def self.hold(folder) = folder.flock(File::LOCK_EX | File::LOCK_NB)

    # Leaves nothing of the folder of a copy, for whoever holds it, since a password can have locked what
    # is there. When its journal has gone into the bakery already, its photos go there too.
    def self.finish(path, held)
      folder = held.path
      ready = File.join(folder, READY)
      if File.exist?(ready)
        take_photos(path, folder) unless Folder.here?(folder)
        # It goes before all else, and the drive hears of that. The program can end while the rest is
        # deleted, and a copy that was given up on would look like one whose journal is in the bakery.
        File.delete(ready)
        Journal.sync(held)
      end
      FileUtils.rm_rf(folder)
    end

    def self.take_photos(path, folder)
      photos = Folder.photos(path)
      names = ComingBack.photos_in(folder)
      names.each { |name| photos.take_over(name, File.join(folder, "Photos", name)) }
      File.open(File.join(path, "Photos")) { |one| Journal.sync(one) } if names.any?
    end
    private_class_method :take_photos

    # The names of the photos in the folder of a copy.
    def self.photos_in(folder)
      photos = File.join(folder, "Photos")
      Dir.exist?(photos) ? Dir.children(photos).grep(Photos::NAME) : []
    end

    # `path` is the bakery's folder, and `copy` is a folder, or a file that a password locks.
    def initialize(path, copy, turns)
      @path = path
      @copy = copy
      @turns = turns
      @folder = File.join(path, FOLDER)
    end

    # Does all of it. The block is called right before the bakery is replaced, and closes it. Nobody has
    # a turn after that. Raises a CannotOpen for a copy that can't be read whole. Until the bakery is
    # replaced, whatever ends this leaves it as it was.
    def call(password = nil, &)
      @turns.reached(0)
      begin_folder
      from = password ? unlock(password) : @copy
      journal = open_journal(from)
      get_ready(from, journal, password ? @turns.part(0.5, 1) : @turns)
      yield
      replace
    rescue SystemCallError => e
      raise CannotOpen.new(:copy_not_opened, e.message)
    ensure
      journal&.close
      clean_up
    end

    private

    # Nobody else may take the folder for one that the end of the program left.
    def begin_folder
      ComingBack.settle(@path)
      FileUtils.mkdir_p(@folder)
      held = File.open(@folder)
      return @held = held if ComingBack.hold(held)

      held.close
      raise InUse, :another_comes_back
    end

    def unlock(password) = LockedCopy.unlock(@copy, password, @folder, @turns.part(0, 0.5))

    def open_journal(from)
      File.open(File.join(from, Journal::NAME), "rb")
    rescue Errno::ENOENT, Errno::ENOTDIR
      raise CannotOpen, File.file?(@copy) ? :no_copy_in_file : :no_copy_in_folder
    end

    # What it leaves is there for the next opening, which does the same.
    def clean_up
      held = @held or return
      ComingBack.finish(@path, held)
    rescue SystemCallError
      nil
    ensure
      held&.close
    end

    def get_ready(from, journal, turns)
      names = ComingBack.photos_in(from)
      sizes = 0
      names.each_slice(100) do |some|
        turns.reached(0)
        sizes += some.sum { |name| File.size(File.join(from, "Photos", name)) }
      end
      after_photos = 0.05 + (sizes.to_f * 0.95 / (sizes + (WEIGHT * journal.size)))
      # Nobody waits for the photos of a copy whose journal can't be read.
      check(journal, turns.part(0, 0.05))
      get_photos(from, names, sizes, turns.part(0.05, after_photos))
      get_journal(journal, turns.part(after_photos, 1))
    end

    def check(journal, turns)
      count = 0
      lines = Journal::Lines.new(journal)
      lines.each { turns.reached(lines.place.size.fdiv(journal.size)) if ((count += 1) % (10 * PIECE)).zero? }
    end

    # Photos that the bakery has already aren't written again. Those of a locked copy are here.
    def get_photos(from, names, sizes, turns)
      ours = Folder.photos(@path)
      folder = File.join(@folder, "Photos")
      FileUtils.mkdir_p(folder)
      drive = OnTheDrive.new(turns)
      read = 0
      names.each do |name|
        file = File.join(from, "Photos", name)
        read += File.size(file)
        if ours[name]
          File.delete(file) if from == @folder
        elsif from != @folder
          bytes = File.binread(file)
          drive.write(File.join(folder, Photos.name(bytes)), bytes)
        end
        # Every one of them can be an empty file.
        turns.reached(read.fdiv([sizes, 1].max))
      end
      drive.settle
    end

    # The bakery can hear from another device meanwhile that somebody is to be forgotten, and the copy
    # has their words. So this looks once more at the end, in the turn that replaces the bakery.
    def get_journal(journal, turns)
      loop do
        before = mark
        forgotten = forgotten_in_bakery { turns.reached(0) }
        facts, ids, place = write_journal(journal, forgotten, turns.part(0, 0.7))
        turns.elsewhere { NotUnderstood.guard { Sense.show_all(facts) } }
        turns.reached(0.8)
        make_checkpoint(Checkpoint::Draft.new(@folder, place, facts, ids), turns.part(0.8, 1)) if place.size > Checkpoint::WORTH
        Journal.put(File.join(@folder, READY), syncing: ->(file) { OnTheDrive.sync(file, turns) }) { |_file| nil }
        break if mark == before || forgotten_in_bakery == forgotten
      end
    end

    # What tells the bakery's journal from itself after another change. It only grows, or another file
    # takes its place.
    def mark
      stat = File.stat(File.join(@path, Journal::NAME))
      [stat.ino, stat.size]
    rescue Errno::ENOENT
      nil
    end

    # The changes by which the bakery forgot somebody, whom a copy from before still has, without those
    # that nobody can make sense of: a copy can be what mends just such a bakery. The block is called now
    # and then.
    def forgotten_in_bakery
      return [] unless Folder.here?(@path)

      forgotten = [] #: Array[Change]
      Journal.texts(File.join(@path, Journal::NAME)).each_with_index do |text, at|
        yield if block_given? && (at % (10 * PIECE)).zero?
        forgotten.concat(forgetting_in(text)) if text.include?('"forgotten"')
      end
      forgotten
    end

    def forgetting_in(text)
      change = NotUnderstood.guard { Journal.change(text) }
      Forgetting.in(change).any? ? [change] : []
    rescue NotUnderstood
      []
    end

    # Writes the journal of the copy without the words of those people. Gives what it comes to: the
    # Facts, the Known, and the Checkpoint::Place of its end.
    def write_journal(journal, forgotten, turns)
      forgetting = Forgetting.new(Forgetting.in(*forgotten))
      facts = Facts.new
      ids = Known.new
      size = sum = count = 0
      Journal.put(File.join(@folder, Journal::NAME), syncing: ->(file) { OnTheDrive.sync(file, turns) }) do |file|
        write = lambda do |line|
          file << line
          size += line.bytesize
          sum = Zlib.crc32(line, sum)
        end
        take = lambda do |change|
          ids << change.id
          facts.take(change)
        end
        write.call(Journal.line({ "bakery" => Journal::VERSION }))
        lines = Journal::Lines.new(journal)
        lines.each do |line, text|
          turns.reached(lines.place.size.fdiv(journal.size)) if ((count += 1) % PIECE).zero?
          NotUnderstood.guard do
            change = Journal.change(text)
            kept = forgetting.call(change)
            write.call(kept.equal?(change) ? line : Journal.line(kept.to_json_hash))
            take.call(kept)
          end
        end
        forgotten.reject { |change| ids.include?(change.id) }.each do |change|
          write.call(Journal.line(change.to_json_hash))
          take.call(change)
        end
        turns.reached(1)
      end
      [facts, ids, Checkpoint::Place.new(size, sum)]
    end

    # The next opening is quick with it, and takes longer without.
    def make_checkpoint(draft, turns)
      pieces = draft.left
      turns.reached(1 - draft.left.fdiv(pieces)) while draft.go_on
    ensure
      draft.give_up
    end

    # The bakery is another one once the journal has its name. Whatever goes wrong before that leaves the
    # one that there was, and whatever does after it is made up for by the next opening.
    def replace
      Folder.set_aside(@path)
      File.rename(File.join(@folder, Journal::NAME), File.join(@path, Journal::NAME))
      begin
        File.open(@path) { |folder| Journal.sync(folder) }
        checkpoint = File.join(@folder, Checkpoint::NAME)
        File.rename(checkpoint, File.join(@path, Checkpoint::NAME)) if File.exist?(checkpoint)
      rescue SystemCallError
        nil
      end
    end
  end
end
