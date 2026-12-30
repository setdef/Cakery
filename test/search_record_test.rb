# frozen_string_literal: true

require "minitest/autorun"
require "tmpdir"
require_relative "../lib/main/core"
require_relative "../lib/storage/search_record"

class SearchRecordTest < Minitest::Test
  def in_a_folder(&) = Dir.mktmpdir { |folder| yield folder, Bakery::SearchRecord.new(folder) }

  def path(folder) = File.join(folder, Bakery::SearchRecord::NAME)
  def steps(record) = record.read.flat_map { |line| JSON.parse(line) }

  def test_it_keeps_what_is_added_in_a_line_for_each_time
    in_a_folder do |folder, record|
      assert_empty record.read
      assert record.append([["token", "a"]], durable: false)
      assert record.append([["off", true]], durable: true)
      again = Bakery::SearchRecord.new(folder)

      assert_equal [2, [["token", "a"], ["off", true]]], [again.read.size, steps(again)]
    end
  end

  def test_it_can_be_written_anew
    in_a_folder do |_, record|
      record.append([["token", "a"]], durable: false)

      assert record.rewrite([["token", "b"]] * 2001)
      assert_equal [3, 2001], [record.read.size, steps(record).size]
    end
  end

  def test_a_line_that_was_cut_short_is_taken_away
    in_a_folder do |folder, record|
      record.append([["token", "a"]], durable: false)
      File.write(path(folder), "[[\"off\"", mode: "a")

      assert_equal [["token", "a"]], steps(record)
      record.append([["off", true]], durable: false)

      assert_equal [["token", "a"], ["off", true]], steps(record)
    end
  end

  def test_a_disk_that_takes_nothing_stops_nobody
    in_a_folder do |folder, _|
      file = File.join(folder, "file")
      File.write(file, "")
      record = Bakery::SearchRecord.new(file)

      refute record.append([["off", true]], durable: false)
      refute record.rewrite([["off", true]])
    end
  end
end
