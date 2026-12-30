# frozen_string_literal: true

# The form of a locked copy, held to the files that its authors publish for whoever reads or
# writes it (test/age), from https://github.com/C2SP/CCTV at b88c4b20. Left out are those for text
# in place of bytes, and for keys in place of a password, which a locked copy never has.
require "digest"
require "minitest/autorun"
require "stringio"
require "zlib"
require_relative "../lib/storage/age"

class AgeTest < Minitest::Test
  Age = Bakery::Age

  # A file of the authors': what is to become of it, and what it is.
  Given = Data.define(:name, :expect, :payload, :key, :password, :file) do
    def self.read(path)
      words, file = File.binread(path).split("\n\n", 2)
      said = words.lines(chomp: true).map { |line| line.split(": ", 2) }.reverse.to_h
      file = Zlib::Inflate.inflate(file) if said["compressed"]
      new(File.basename(path), said["expect"], said["payload"], [said["file key"]].pack("H*"), said["passphrase"], file)
    end
  end
  GIVEN = Dir[File.join(__dir__, "age", "*")].map { |path| Given.read(path) }

  # What became of a file, in the authors' words, and what it gave until then.
  def outcome(given)
    io = StringIO.new(given.file)
    got = "".b
    read = given.password ? Age.open(io, given.password) : with_key(io, given.key)
    while (bytes = read.read(Age::CHUNK))
      got << bytes
    end
    ["success", got]
  rescue Age::NotAge then ["header failure", got]
  rescue Bakery::WrongPassword, Age::NoPassword then ["no match", got]
  rescue Age::Broken then [read ? "payload failure" : "HMAC failure", got]
  end

  # Most of the files are for a key that takes other ciphers, and say what comes out of that.
  def with_key(io, key)
    Age::Header.read(io).check(key)
    Age::Reader.new(io, key)
  end

  def test_the_files_of_its_authors_come_out_as_they_say
    assert_operator GIVEN.size, :>, 70
    GIVEN.each do |given|
      became, got = outcome(given)

      assert_equal given.expect, became, given.name
      assert_equal given.payload, Digest::SHA256.hexdigest(got), given.name if given.payload
    end
  end

  # What comes out as it went in: the header by its text, and the rest with the same key and nonce.
  def test_what_the_authors_wrote_is_written_the_same
    GIVEN.select { |given| given.expect == "success" }.each do |given|
      io = StringIO.new(given.file)
      header = Age::Header.read(io)
      nonce = given.file.byteslice(io.pos, Age::NONCE)
      payload = Age::Reader.new(io, given.key)
      out = StringIO.new("".b)
      header.with(mac: header.sum(given.key)).write(out)
      writer = Age::Writer.new(out, given.key, nonce:)
      while (bytes = payload.read(777))
        writer.write(bytes)
      end
      writer.close

      assert_equal given.file, out.string, given.name
    end
  end

  def locked(bytes, password = "tart")
    out = StringIO.new("".b)
    Age.lock(out, password, factor: 2) { |file| file.write(bytes) }
    out.string
  end

  def opened(file, password = "tart") = Age.open(StringIO.new(file), password).read

  def test_a_password_opens_what_it_locked_and_no_other_does
    [0, 1, Age::CHUNK - 1, Age::CHUNK, Age::CHUNK + 1, Age::CHUNK * 2].each do |size|
      bytes = Random.bytes(size)

      assert_equal bytes, opened(locked(bytes))
      assert_raises(Bakery::WrongPassword) { opened(locked(bytes), "tarts") }
    end
  end

  def test_two_files_of_the_same_have_nothing_in_common
    one, other = Array.new(2) { locked("rosettes " * 100).lines.drop(1).join }

    assert_empty one.bytes.each_slice(16).to_a & other.bytes.each_slice(16).to_a
  end

  # Anybody can write a file that takes all of a device's memory to open.
  def test_a_file_that_takes_too_much_is_refused_before_anything_is_worked_out
    file = locked("rosettes").sub(/^(-> scrypt \S+) 2$/) { "#{$1} #{Age::MOST + 1}" }

    assert_equal :too_much_memory, assert_raises(Age::NotAge) { opened(file) }.reason
  end

  def test_first_lines_that_somebody_changed_or_that_never_end_are_refused
    file = locked("rosettes")
    mac = file.lines[3].to_s
    other = "--- #{Age::Text.encode(Random.bytes(32))}\n"

    assert_raises(Age::Broken) { opened(file.sub(mac) { other }) }
    assert_raises(Age::NotAge) { opened(Age::Header::FIRST + other) }
    assert_raises(Age::NotAge) { opened(Age::Header::FIRST + ("-> way\n\n" * Age::Header::LINES) + other) }
    assert_raises(Age::NotAge) { opened("#{Age::Header::FIRST}-> #{'w' * Age::Header::LONGEST}\n\n#{other}") }
  end

  def test_whoever_waits_gets_their_turn_meanwhile
    turns = 0
    out = StringIO.new("".b)
    Age.lock(out, "tart", factor: 14, wait: -> { turns += 1 }) { |file| file.write("rosettes") }
    before = turns

    assert_operator before, :>, 0
    assert_equal "rosettes", Age.open(StringIO.new(out.string), "tart", wait: -> { turns += 1 }).read
    assert_operator turns, :>, before
  end

  def test_an_owner_is_safe_from_a_quick_guess = assert_equal(18, Age::FACTOR)

  def test_it_tells_what_it_is_of
    assert Age.age?(StringIO.new(locked("rosettes")))
    refute Age.age?(StringIO.new("PK\x03\x04"))
    refute Age.age?(StringIO.new(""))
  end
end
