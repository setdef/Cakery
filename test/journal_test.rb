# frozen_string_literal: true

# What somebody did is there tomorrow, whatever ends the program, the power, or the disk.
require "minitest/autorun"
require "open3"
require "rbconfig"
require "tmpdir"
require_relative "../lib/storage/book"

class JournalTest < Minitest::Test
  Journal = Bakery::Journal

  def setup = @folder = Dir.mktmpdir
  def teardown = FileUtils.remove_entry(@folder)
  def path = File.join(@folder, Journal::NAME)
  def change(count) = Bakery::Change.new(id: "mac-#{count}", at: count, act: "New Order", writes: { ["order", "o#{count}"] => { "message" => Bakery::Write.new("Félicitations", []), "tiers" => Bakery::Write.new(count, []) } })

  # Opens the journal, and closes it whatever happens.
  def journal
    opened = Journal.open(@folder)
    yield opened
  ensure
    opened&.close
  end

  def add(*counts) = journal { |one| counts.each { |count| one.add(change(count)) } }
  # What the file has, and the same as the bakery reads it while it opens.
  def kept = journal { |one| one.changes.map(&:at).tap { |all| assert_equal all, one.known.last.map(&:at).to_a } }

  def test_a_change_is_there_when_the_bakery_opens_again
    add(1, 2)

    assert_equal([change(1), change(2)], journal { |one| one.changes.to_a })
  end

  # The power can go at any byte of a change.
  def test_a_change_that_was_cut_short_anywhere_is_gone_and_the_others_are_whole
    add(1)
    whole = File.binread(path)
    line = Journal.line(change(2).to_json_hash).b
    line.bytesize.times do |length|
      File.binwrite(path, whole + line.byteslice(0, length))
      add(3)

      # Only the end of the line is missing at last.
      assert_equal length == line.bytesize - 1 ? [1, 2, 3] : [1, 3], kept, "after #{length} bytes"
    end
  end

  # Another Ruby adds changes and says so of each that is kept, until it is killed.
  def test_what_was_kept_survives_the_end_of_the_program_at_any_moment
    script = "require ARGV[0]; j = Bakery::Journal.open(ARGV[1]); $stdout.sync = true; " \
             "(1..).each { |n| j.add(Bakery::Change.new(id: n.to_s, at: n, act: 'A', writes: { ['order', 'a'] => { 'notes' => Bakery::Write.new('x' * 20_000, []) } })); puts n }"
    12.times do |round|
      Open3.popen2(RbConfig.ruby, "-e", script, File.expand_path("../lib/storage/book", __dir__), File.join(@folder, round.to_s)) do |_, out, program|
        said = out.gets
        sleep(rand * 0.05)
        Process.kill(:KILL, program.pid)
        said = [said, *out.read.lines].grep(/\n\z/).last.to_i
        program.join
        opened = Journal.open(File.join(@folder, round.to_s))

        assert_includes [said, said + 1], opened.changes.count
        opened.close
      end
    end
  end

  # A limit on the size of a file stops a write in the middle, as a full disk does.
  def test_a_change_that_does_not_fit_on_the_disk_is_refused_and_the_next_one_is_kept
    script = <<~RUBY
      require ARGV[0]
      trap(:XFSZ, "IGNORE")
      book = Bakery::Book.new(Bakery::Journal.open(ARGV[1]))
      book.write("Note", { ["order", "a"] => { "notes" => "short" } })
      Process.setrlimit(:FSIZE, File.size(File.join(ARGV[1], Bakery::Journal::NAME)) + 300)
      begin
        book.write("Note", { ["order", "a"] => { "notes" => "long" * 1000 } })
      rescue Bakery::NotKept => e
        puts e.message, book.facts[["order", "a"]]["notes"]
      end
      book.write("Note", { ["order", "a"] => { "notes" => "again" } })
    RUBY
    out, status = Open3.capture2e(RbConfig.ruby, "-e", script, File.expand_path("../lib/storage/book", __dir__), @folder)

    assert_predicate status, :success?, out
    assert_match(/\Anot_saved: .*\nshort\n\z/, out)
    assert_equal(%w[short again], journal { |one| one.changes.map { |change| change.writes.values.first["notes"].value } })
  end

  # Turns each byte of the file into another, one at a time.
  def test_damage_anywhere_is_found_and_the_file_is_left_as_it_is
    add(1, 2)
    whole = File.binread(path)
    whole.bytesize.times do |place|
      damaged = whole.dup.tap { |bytes| bytes.setbyte(place, bytes.getbyte(place) ^ 1) }
      File.binwrite(path, damaged)
      next assert_equal([1, 2], kept) if place == whole.bytesize - 1

      error = assert_raises(Bakery::Damaged, "at byte #{place}") { kept }

      assert_empty [1, 2] - [*error.changes.map(&:at), *error.lines.flat_map { |line| [line - 1, line] }]
      assert_equal damaged, File.binread(path)
    end
  end

  def test_an_empty_file_and_one_of_something_else_are_not_taken_for_a_new_bakery
    { "" => Bakery::Damaged, "Dear diary\n" => Bakery::NotUnderstood }.each do |text, why|
      File.write(path, text)

      assert_raises(why) { kept }
      assert_equal text, File.read(path)
    end
  end

  def test_a_file_of_a_later_version_is_left_alone
    File.write(path, Journal.line({ "bakery" => 2 }))

    assert_raises(Bakery::TooNew) { kept }
    assert_equal Journal.line({ "bakery" => 2 }), File.read(path)
  end

  def test_only_one_copy_of_the_app_has_it_open
    journal { assert_raises(Bakery::InUse) { Journal.open(@folder) } }

    assert_empty kept
  end
end
