# frozen_string_literal: true

require "fileutils"
require "json"
require "zlib"
require_relative "../bakery/opening/boundary"
require_relative "../bakery/not_kept"
require_relative "change"
require_relative "checkpoint"
require_relative "facts"
require_relative "known"

module Bakery
  # The file with every change that was made at the bakery, a line for each. A change goes
  # to the end, and leaves the lines before it alone. So whatever ends the program or
  # the power in the middle of a change can harm only that change.
  class Journal
    NAME = "bakery.jsonl"
    VERSION = 1
    # F_FULLFSYNC in Apple's <fcntl.h>, which Ruby's Fcntl leaves out. It has the drive
    # write what it has in its memory, and `fsync` doesn't.
    FULL_SYNC = 51

    class << self
      # Opens the journal in a folder, and begins one where there is none.
      # Raises a CannotOpen when it can't be read.
      def open(folder)
        path = File.join(folder, NAME)
        write(path) unless File.exist?(path)
        new(path)
      end

      # Puts a whole journal in the place of the one at a path, at once or not at all. What a
      # Checkpoint has of the one before can be more than anybody may keep, so that goes first.
      def write(path, changes = [])
        Checkpoint.forget(File.dirname(path))
        write_file(path, Enumerator.new { |lines| (lines << line({ "bakery" => VERSION })) && changes.each { |change| lines << line(change.to_json_hash) } })
      end

      # Writes parts into a file that is there whole, or not at all.
      def write_file(path, parts) = put(path) { |file| parts.each { |part| file << part } }

      # The same with what the block writes to the file that it gets. `syncing` has the drive write
      # that, where somebody can't wait for it.
      def put(path, syncing: method(:sync))
        FileUtils.mkdir_p(File.dirname(path))
        File.open("#{path}.new", "wb") do |file|
          yield file
          syncing.call(file)
        end
        File.rename("#{path}.new", path)
        File.open(File.dirname(path)) { |folder| sync(folder) }
      ensure
        # What didn't fit takes no room on a full disk.
        FileUtils.rm_f("#{path}.new")
      end

      # A line has a checksum before its text, so that damage shows.
      def line(hash) = JSON.generate(hash).then { |text| "#{checksum(text)} #{text}\n" }

      # The text of a line, or nil when it isn't as it was written.
      def text(line) = line.byteslice(9..).to_s.chomp.then { |text| text.force_encoding(Encoding::UTF_8) if line.start_with?("#{checksum(text)} ") }

      # The changes in the file at a path, without the lines that can't be read. With `from`, only
      # those after so many bytes, and with `to`, only those before, where a line ends at either.
      def changes(path, from: 0, to: nil)
        Enumerator.new { |changes| texts(path, from:, to:).each { |text| changes << change(text) } }
      end

      # The texts of the same.
      def texts(path, from: 0, to: nil)
        Enumerator.new do |texts|
          File.open(path, "rb") do |file|
            file.seek(from)
            at = from.zero? ? file.gets.to_s.bytesize : from
            while (to.nil? || at < to) && (line = file.gets)
              at += line.bytesize
              text(line)&.then { |text| texts << text }
            end
          end
        end
      end

      # The change that a line has, by the text of that.
      def change(text) = Change.from(JSON.parse(text, freeze: true))

      def sync(file)
        file.flush
        file.fcntl(FULL_SYNC, 0)
      rescue Errno::EINVAL, Errno::ENOTTY, Errno::ENOTSUP
        # A drive on a network, or another system.
        file.fsync
      end

      private

      def checksum(text) = format("%08x", Zlib.crc32(text))
    end

    # The lines of a journal's file, which this only reads.
    class Lines
      # `from` is the Checkpoint::Place to begin at, where a line ends.
      def initialize(file, from = Checkpoint::Place.new(0, 0))
        @file = file
        @from = from
        @end = from.size
        @sum = from.sum
        @unended = false
      end

      # Where the last line ends that the block got.
      def place = Checkpoint::Place.new(@end, @sum)
      # Whether only the end of the last line is missing or damaged.
      def unended? = @unended

      # Calls the block with each change's line and its text. Raises a TooNew, and at the end a Damaged
      # when any line isn't as it was written.
      def each
        damaged = [] #: Array[Integer]
        count = @from.size.zero? ? 0 : 1
        readable = count.positive?
        @file.pos = @from.size
        # Nothing here asks the file where it is: Ruby then reads the next line from the drive again, for
        # each line of years.
        size = @file.size
        while @end < size
          line = ended(@file.gets.to_s) or break
          text = Journal.text(line)
          damaged << (count + 1) unless text
          readable ||= !text.nil?
          @end += line.bytesize
          @sum = Zlib.crc32(line, @sum)
          count.zero? ? check_version(text) : yield(line, text) if text
          count += 1
        end
        # Damage leaves some lines, and another program writes none that can be read.
        raise NotUnderstood unless readable || size.zero?

        damaged << 1 if count.zero?
        raise Damaged.new(damaged, Journal.changes(@file.path)) if damaged.any?
      end

      private

      def check_version(text)
        later = NotUnderstood.guard { JSON.parse(text).fetch("bakery") > VERSION }
        raise TooNew if later
      end

      # A line with its end, also when only that is missing or damaged. Another last line
      # without one is nil: `add` never returned for it, so nobody saw that change made.
      def ended(line)
        return line if line.end_with?("\n")

        text = [line, line.chop].find { |one| Journal.text(one) } or return
        @unended = true
        "#{text}\n"
      end
    end

    attr_reader :path

    def initialize(path)
      @path = path
      open_file
    end

    # Returns once the changes are on the drive. Raises NotKept when they can't be, and the
    # journal is then as it was before.
    def add(*changes)
      raise NotKept, :left_closed if @file.closed?

      lines = changes.map { |change| Journal.line(change.to_json_hash) }.join
      append(lines)
      Journal.sync(@file)
      @unread = nil
      @end = @file.size
      @sum = Zlib.crc32(lines, @sum)
    rescue SystemCallError => e
      take_back
      raise NotKept.new(:not_saved, e.message)
    end

    # The changes, read from the file one by one, since years of them take much memory.
    def changes = Journal.changes(path)

    # What it comes to: the Facts, the Known, and the changes that aren't in these yet. A Checkpoint
    # spares reading those of years.
    def known
      return [Facts.new, Known.new, later] unless @checkpoint

      # The app makes others while the journal is open, and nobody else does then.
      checkpoint = Checkpoint.in(File.dirname(path))
      size = checkpoint&.place&.size.to_i
      facts, ids = checkpoint&.read { without_checkpoint(size) }
      facts && ids ? [facts, ids, later(size)] : [Facts.new, Known.new, without_checkpoint]
    end

    # Whether what it comes to is all known to be fit for a screen, but for the changes that `known` gives.
    def shown? = @checkpoint&.shown? || false

    # Begins a Checkpoint of what the journal comes to, once it has grown by enough since the
    # last one, or when another version of the app made that. Returns the Checkpoint::Draft, or nil.
    def draft(facts, ids)
      folder = File.dirname(path)
      last = Checkpoint.in(folder)
      done = last&.shown? ? last.place.size : 0
      Checkpoint::Draft.new(folder, Checkpoint::Place.new(@end, @sum), facts, ids) if @end - done > Checkpoint::WORTH
    end

    # Writes the changes as the block has them, without those that it gives nil for, and others
    # after them. All of it is there or nothing, as with `add`.
    def rewrite(others, &)
      Journal.write(path, [changes.lazy.filter_map(&), others].lazy.flat_map(&:itself))
      close
      open_file
    rescue SystemCallError => e
      raise NotKept.new(:not_saved, e.message)
    end

    def close = @file.close

    private

    def open_file
      @file = File.open(path, "r+b")
      raise InUse unless @file.flock(File::LOCK_EX | File::LOCK_NB)

      check
    rescue CannotOpen
      close
      raise
    end

    # The changes after so many bytes: by the texts from the check of the file, the first time, and
    # otherwise from the file, since those texts take much memory and lack what came since.
    def later(from = 0)
      texts = @unread
      @unread = nil
      return Journal.changes(path, from:) unless texts && from == @checkpoint&.place&.size.to_i

      texts.lazy.map { |text| Journal.change(text) }
    end

    # Deletes a Checkpoint that makes no sense, since nobody would make another one, and gives the
    # changes in the first bytes, or all of them.
    def without_checkpoint(size = nil)
      Checkpoint.forget(File.dirname(path))
      Journal.changes(path, to: size)
    end

    # Past Ruby's buffer, which would keep what didn't fit on a full disk, and write it
    # with whatever comes next.
    def append(lines)
      lines = lines.b
      lines = lines.byteslice(@file.syswrite(lines)..) until lines.empty?
    end

    # Finds out whether all of the file is as it was written. It was as far as a Checkpoint goes
    # whose checksum the file has, and the lines after that are read one by one. Their texts stay
    # here for `known`, which would otherwise read and check them a second time.
    def check
      place = (@checkpoint = Checkpoint.in(File.dirname(path)))&.place
      return check_from(place) if place && sum(place.size) == place.sum

      @checkpoint = nil
      check_lines
    end

    # The checksum of the first bytes.
    def sum(size)
      @file.rewind
      sum = 0
      while size.positive? && (bytes = @file.read([size, 1 << 20].min))
        sum = Zlib.crc32(bytes, sum)
        size -= bytes.bytesize
      end
      sum
    end

    def check_from(place)
      check_lines(place)
    rescue Damaged
      # Says which lines of the whole file are damaged.
      check_lines
    end

    def check_lines(from = Checkpoint::Place.new(0, 0))
      unread = [] #: Array[String]
      lines = Lines.new(@file, from)
      lines.each { |_line, text| unread << text }
      @end = lines.place.size
      @sum = lines.place.sum
      @file.pwrite("\n", @end - 1) if lines.unended?
      @unread = unread
      take_back
    end

    # Leaves nothing of a change that wasn't kept. When that fails too, the journal takes no
    # other change, which would become part of the broken line.
    def take_back
      @file.truncate(@end)
      @file.seek(0, IO::SEEK_END)
    rescue SystemCallError
      @file.close
    end
  end

  # Keeps nothing, for a bakery to try things on.
  class NoJournal
    attr_reader :changes

    def initialize = @changes = []
    def known = [Facts.new, Known.new, changes]
    def shown? = false
    def draft(_facts, _ids) = nil
    def add(*others) = changes.concat(others)
    def rewrite(others, &) = @changes = [*changes.filter_map(&), *others]
    def close = nil
  end
end
