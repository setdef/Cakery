# frozen_string_literal: true

require "digest"
require "fileutils"
require "json"
require "zlib"

module Bakery
  # What a Checkpoint has is whole and can't be meant, as after a fault of the app's. The journal says
  # the same.
  class NoSense < StandardError
    def self.guard
      yield
    rescue StandardError
      raise self
    end
  end

  # The facts as they were after so many bytes of the journal, in a file beside it. A bakery
  # with years of orders opens from there, and reads only the changes that came later.
  #
  # Nothing rests on it. It counts only for a journal that begins with the very bytes that it
  # was made of, only when it is whole, and only for the code that makes facts of a journal in the
  # same way. In any other case, the app reads the journal from its beginning. It has what customers said of themselves, so it goes whenever the journal
  # is written anew, as it is when somebody is forgotten.
  class Checkpoint
    NAME = "Checkpoint.jsonl"
    # The files that decide what a journal comes to, and what a checkpoint has of that. They use no other
    # of the bakery's but the errors that they raise.
    MAKES = File.join(__dir__.to_s, "{change,checkpoint,facts,journal,known}.rb")
    # Those that decide whether a screen can show it.
    SHOWS = File.join(File.expand_path("..", __dir__.to_s), "{bakery/*,storage/*,storage/age/*}.rb")
    # So many things go into the file at once, which takes a few milliseconds.
    PIECE = 400
    # So many ids of changes, too.
    IDS = 5_000
    # From so many bytes of the journal on, another one is worth making: some 3,000 changes,
    # which take a twentieth of a second to read.
    WORTH = 1_000_000

    # The last line.
    WHOLE = "whole"
    # Who made one in an app without the files of its code.
    NOBODY = "nobody"
    private_constant :NOBODY

    # The beginning of a journal: how many bytes it has, and their checksum.
    Place = Data.define(:size, :sum)

    class << self
      # What tells the code that makes facts in this version of the app from that of any other, a later one
      # too: a digest. An app that has no files of it can trust none.
      def maker = @maker ||= digest(MAKES)
      # The same of the code that shows them.
      def reader = @reader ||= digest(SHOWS)

      # The one in a folder, or nil when there is none, or none that this version of the app could have
      # made.
      def in(folder)
        path = File.join(folder, NAME)
        return unless File.exist?(path)

        first = File.open(path, "rb") { |file| Journal.text(file.gets.to_s) } or return
        head = JSON.parse(first)
        new(path, Place.new(head.fetch("size"), head.fetch("sum")), shown: head["reader"] == reader) if head["checkpoint"] == maker && maker != NOBODY
      end

      # Deletes the one in a folder, and one that the end of the program left unfinished.
      def forget(folder) = ["", ".new"].each { |ending| FileUtils.rm_f(File.join(folder, NAME + ending)) }

      private

      def digest(files) = Dir[files].sort.then { |all| all.empty? ? NOBODY : Digest::SHA256.hexdigest(all.map { |file| File.binread(file) }.join) }
    end

    # The Place in the journal that it is about.
    attr_reader :place

    def initialize(path, place, shown:)
      @path = path
      @place = place
      @shown = shown
    end

    # Whether the bakery was open with all of it in this very version of the app, so that a screen can
    # show it.
    def shown? = @shown

    # What the first bytes of the journal come to: the Facts, and the Known. It is nil when the file
    # isn't whole, or makes no sense, since the journal has all of it too. What few acts need stays a
    # text until then, since the app opens sooner so. When that makes no sense, the block given here
    # gives those first changes again.
    def read(&changes)
      head, *lines = File.readlines(@path, mode: "rb")
      texts = lines.filter_map { |line| Journal.text(line) }
      return unless head && texts.size == lines.size && texts.pop == JSON.generate(WHOLE)

      count = JSON.parse(Journal.text(head).to_s).fetch("ids")
      # Each list has a `map` of its own: one that Ruby cuts from another shares its memory, and keeps
      # all that is in it.
      ids = texts.first(count).map { |text| read_later(text) }
      pieces = texts.drop(count).map { |text| read_later(text) }
      [Facts.from(pieces, &facts_of(changes)), Known.new(ids, &ids_of(changes))] if ids.size == count
    rescue StandardError
      nil
    end

    private

    # A block refers to every variable around it for as long as it lasts, which in `read` are all of
    # the file. So each is made here, where that is one line, or none.
    def read_later(text) = -> { JSON.parse(text, freeze: true) }
    def facts_of(changes) = -> { Facts.of(changes.call) }
    def ids_of(changes) = -> { changes.call.map(&:id) }

    # One that is being made, a piece at a time, so that whoever is at work meanwhile never
    # waits for it. The facts have to stay as they are until it is done.
    class Draft
      attr_reader :place

      def initialize(folder, place, facts, ids)
        @path = File.join(folder, NAME)
        @place = place
        ids = ids.pieces(IDS)
        @pieces = [-> { { "checkpoint" => Checkpoint.maker, "reader" => Checkpoint.reader, "ids" => ids.size, **place.to_h.transform_keys(&:to_s) } }, *ids, *facts.pieces(PIECE), -> { WHOLE }]
        @file = File.open("#{@path}.new", "wb")
      end

      # How many pieces there are to write.
      def left = @pieces.size

      # Writes another piece. Returns whether there is more. The file has a checksum in each
      # line, so it need not be on the drive to be trusted.
      def go_on
        piece = @pieces.shift
        @file << Journal.line(piece.call) if piece
        return true if @pieces.any?

        @file.close
        File.rename("#{@path}.new", @path)
        false
      rescue SystemCallError, NoSense
        # As on a full disk, or when the one before had a piece that makes no sense. The next opening
        # takes longer, and that is all.
        give_up
        false
      end

      # Leaves nothing of it.
      def give_up
        @file.close
      rescue SystemCallError
        nil
      ensure
        FileUtils.rm_f("#{@path}.new")
      end
    end
  end
end
