# frozen_string_literal: true

# A bakery with years of orders opens from what the journal came to the last time. Nobody may
# ever see another bakery for that than the one that the journal has.
require "minitest/autorun"
require "objspace"
require "open3"
require "tmpdir"
require_relative "forgotten"
require_relative "fake_history"
require_relative "on_record"
require_relative "bakery_parts"
require_relative "order_parts"
require_relative "../lib/main/core"

class CheckpointTest < Minitest::Test
  Checkpoint = Bakery::Checkpoint
  Journal = Bakery::Journal
  Facts = Bakery::Facts
  ORDER = %w[order o1].freeze
  LONG = "x" * Checkpoint::WORTH

  def setup = @folder = Dir.mktmpdir

  def teardown
    @book&.close
    FileUtils.remove_entry(@folder)
  end

  def path(name = Checkpoint::NAME) = File.join(@folder, name)

  def open_again
    @book&.close
    @book = nil
    @journal = Journal.open(@folder)
    @book = Bakery::Book.new(@journal)
  end

  def write(**fields) = @book.write("Change", { ORDER => fields.transform_keys(&:to_s) })

  # Enough that a checkpoint is worth making, and that made.
  def with_checkpoint
    open_again
    write(notes: LONG, message: "Bon Voyage", tiers: 1)
    write(tiers: 2)
    nil while @book.prepare
    @whole = File.binread(path)
  end

  # How many changes the bakery reads from the journal as it opens.
  def read_as_it_opens
    @book.close
    @book = nil
    journal = Journal.open(@folder)
    journal.known.last.count
  ensure
    journal&.close
  end

  # All that facts have, as text.
  def all(facts) = facts.pieces(2).map { |piece| JSON.generate(piece.call) }

  def test_the_bakery_opens_from_there_with_what_came_later
    with_checkpoint
    write(tiers: 3)
    open_again

    assert_equal({ "notes" => LONG, "message" => "Bon Voyage", "tiers" => 3 }, @book.facts[ORDER])
    assert_equal 3, @book.changes.count
    write(tiers: 4)

    assert_equal 2, read_as_it_opens
  end

  def test_none_is_made_before_there_is_much_to_read
    open_again
    write(tiers: 1)

    refute @book.prepare
    refute_path_exists path
    with_checkpoint

    refute @book.prepare
    write(notes: "#{LONG}y")

    assert @book.prepare
  end

  # What two devices have yet to agree on, who did what, and what has yet to arrive are in it too.
  def test_facts_come_back_as_they_were_and_go_on_alike
    books = %w[owner ada].map { |by| Bakery::Book.new(by: (by unless by == "owner")) }
    share = -> { books.permutation(2) { |one, other| one.receive(other.changes.dup) } }
    books.first.write("New Order", { ORDER => { "message" => "Bon Voyage", "tiers" => 1 }, %w[customer c] => { "name" => "Ada" } })
    share.call
    books.each_with_index { |book, index| book.write("Change", { ORDER => { "message" => "Farewell #{index}" } }) }
    share.call
    books.last.write("Change", { ORDER => { "message" => "Adieu", "tiers" => 2 } })
    changes = books.last.changes.map { |change| Bakery::Change.from(JSON.parse(JSON.generate(change.to_json_hash))) }

    [changes, changes.reverse, changes.rotate(2)].each do |some|
      (0..some.size).each do |place|
        straight = Facts.new
        some.first(place).each { |change| straight.take(change) }
        back = Facts.from(straight.pieces(1).map { |piece| JSON.generate(piece.call).then { |text| -> { JSON.parse(text, freeze: true) } } })

        assert_equal all(straight), all(back)
        some.drop(place).each { |change| [straight, back].each { |facts| facts.take(change) } }

        assert_equal all(straight), all(back)
        assert_equal(*[straight, back].map { |facts| [facts.others(ORDER, "message"), facts.by(ORDER, "tiers"), facts.over(ORDER, "message")] })
      end
    end
  end

  # Reading who wrote each field of years takes too long as the app opens.
  def test_who_wrote_the_fields_of_some_things_is_read_once_somebody_asks_of_one
    book = Bakery::Book.new
    4.times { |id| book.write("New Order", { ["order", "o#{id}"] => { "tiers" => id } }) }
    asked = []
    facts = Facts.from(book.facts.pieces(2).each_with_index.map { |piece, index| -> { (asked << index) && piece.call } })

    assert_equal([4, 0, 2], asked)
    assert_equal book.facts.over(%w[order o3], "tiers"), facts.over(%w[order o3], "tiers")
    assert_empty facts.over(%w[order o9], "tiers")
    assert_equal book.facts.over(%w[order o2], "tiers"), facts.over(%w[order o2], "tiers")
    assert_equal [4, 0, 2, 3], asked
  end

  # The app has the bakery open all day, so what it needs no more has to go.
  def test_an_opening_from_a_checkpoint_keeps_no_second_copy_of_it
    strings = -> { 3.times { GC.start } && ObjectSpace.memsize_of_all(String) }
    changes = Array.new(20_000) { |i| Bakery::Change.new(id: "change-#{i}", at: i, act: "Change", writes: { ["order", "order-#{i}"] => { "notes" => Bakery::Write.new("#{i} #{'y' * 300}", []) } }) }
    Journal.write(path(Journal::NAME), changes)
    changes = nil
    open_again
    nil while @book.prepare
    @book.close
    @book = @journal = nil
    before = strings.call
    open_again
    kept = strings.call - before

    assert_nil changes
    assert_equal 1, @book.facts[%w[order order-0]].size
    assert_operator kept, :<, File.size(path) * 2
  end

  def test_the_journal_gives_each_change_once_after_another_checkpoint
    with_checkpoint
    open_again
    write(notes: "#{LONG}y")
    nil while @book.prepare
    _, ids, later = @journal.known

    assert_equal @book.changes.map(&:id).sort, [*ids.pieces(5).flat_map(&:call), *later.map(&:id)].sort
  end

  def test_a_change_that_the_checkpoint_knows_of_is_not_taken_in_again
    with_checkpoint
    changes = @book.changes.to_a
    open_again
    write(tiers: 5)

    assert_nil @book.receive([*changes, *@book.changes])
    assert_equal 5, @book.facts[ORDER]["tiers"]
  end

  # Each time, and also after another change, whoever asks hears of all of it.
  def test_what_a_journal_comes_to_is_all_of_it_whenever_somebody_asks
    whole = -> { @journal.known.then { |facts, ids, later| [ids.pieces(5).flat_map(&:call).size + later.map { |change| facts.take(change) }.to_a.size, facts[ORDER]["tiers"]] } }
    open_again
    write(notes: LONG, tiers: 1)
    @book.close
    @journal = Journal.open(@folder)

    assert_equal [[1, 1]] * 2, Array.new(2) { whole.call }
    @journal.close
    @book = nil
    with_checkpoint
    count = @book.changes.count
    write(tiers: 7)
    @book.close
    @journal = Journal.open(@folder)

    assert_equal [[count + 1, 7]] * 2, Array.new(2) { whole.call }
    @journal.close
    @journal = Journal.open(@folder)
    @journal.add(Bakery::Change.new(id: "later", at: 9, act: "Note", writes: { ["order", "o2"] => { "tiers" => Bakery::Write.new(9, []) } }))

    assert_equal [count + 2, 7], whole.call
  ensure
    @journal&.close
    @book = nil
  end

  def test_a_checkpoint_that_is_damaged_counts_for_nothing_and_another_is_made
    with_checkpoint
    # The long text would take a million rounds.
    text = @whole.index("x" * 100)
    places = [*0...text, *(text + LONG.size)...@whole.size].each_slice(23).map(&:first)
    places.each do |place|
      File.binwrite(path, @whole.dup.tap { |bytes| bytes.setbyte(place, bytes.getbyte(place) ^ 1) })
      open_again

      assert_equal 2, @book.facts[ORDER]["tiers"], "with another byte at #{place}"
    end
    assert @book.prepare
  end

  def test_a_checkpoint_that_is_cut_short_counts_for_nothing
    with_checkpoint
    lines = @whole.lines
    lines.size.times do |count|
      File.binwrite(path, lines.first(count).join)
      open_again

      assert_equal 2, @book.facts[ORDER]["tiers"], "with #{count} lines"
    end
  end

  # As a fault in the app could write one.
  def test_a_checkpoint_that_makes_no_sense_counts_for_nothing
    with_checkpoint
    ["things", [["order", 5, nil]], [1, 2, 3], { "ids" => 1 }].each do |piece|
      head, ids, *, last = @whole.lines
      File.binwrite(path, [head, ids, Journal.line(piece), last].join)
      open_again

      assert_equal 2, @book.facts[ORDER]["tiers"], "with #{piece}"
    end
  end

  # The lines that are read once somebody asks. The journal says the same, so nobody meets anything.
  def test_a_line_that_makes_no_sense_later_is_read_from_the_journal
    with_checkpoint
    writers = @whole.lines.index { |line| line.include?(%([[["#{@book.changes.first.id}")) }
    before = [@book.facts.over(ORDER, "message"), @book.facts.over(ORDER, "tiers")]
    ["ids", [1], [[["a", 1], [7]]], [[[], []]]].product([1, writers]).each do |nonsense, line|
      File.binwrite(path, @whole.lines.tap { |lines| lines[line] = Journal.line(nonsense) }.join)
      open_again

      assert_equal 2, read_all, "with #{nonsense} in line #{line}"
      assert_equal before, [@book.facts.over(ORDER, "message"), @book.facts.over(ORDER, "tiers")]
      refute_path_exists path
      write(tiers: 3)
      open_again

      assert_equal [3, 3], [@book.facts[ORDER]["tiers"], @book.changes.count]
      write(tiers: 2) && @book.leave_out(@book.changes.map(&:id).last(2))
    end
  end

  # How many changes the book has, after it was handed all of them once more.
  def read_all = @book.receive(@book.changes.to_a) || @book.changes.count

  # An answer without some of them would have the book take in changes twice.
  def test_ids_that_nobody_can_read_are_asked_for_again_each_time
    known = Bakery::Known.new([-> { ["a"] }, -> { raise IOError }]) << "b"

    assert_includes known, "b"
    2.times { assert_raises(Bakery::NoSense) { known.include?("a") } }
    tries = 0
    known = Bakery::Known.new([-> { [1] }]) { (tries += 1) == 1 ? raise(IOError) : ["a"] }

    assert_raises(IOError) { known.include?("a") }
    assert_equal [true, false, 2], [known.include?("a"), known.include?("c"), tries]
  end

  # Whoever is at work waits for each piece.
  def test_no_piece_has_more_than_so_many_ids
    open_again
    write(notes: LONG)
    @book.receive(Array.new(Checkpoint::IDS * 2) { |i| Bakery::Change.new(id: "c#{i}", at: i, act: "A", writes: { ORDER => { "tiers" => Bakery::Write.new(i, []) } }) })
    2.times do
      nil while @book.prepare
      sizes = File.readlines(path)[1, 3].map { |line| JSON.parse(Journal.text(line)).size }

      assert_equal [Checkpoint::IDS, Checkpoint::IDS, 1], sizes
      open_again
      write(notes: LONG)
    end
  end

  def test_one_of_another_version_or_of_another_journal_counts_for_nothing
    with_checkpoint
    File.binwrite(path, [Journal.line({ "checkpoint" => "another version of the app", "size" => 5, "sum" => 5 }), *@whole.lines.drop(1)].join)

    assert_equal 2, read_as_it_opens
    @book = nil
    Journal.write(path(Journal::NAME), [Bakery::Change.new(id: "a", at: 1, act: "Note", writes: { ORDER => { "tiers" => Bakery::Write.new(7, []) } })])

    refute_path_exists path
    File.binwrite(path, @whole)
    open_again

    assert_equal 7, @book.facts[ORDER]["tiers"]
  end

  # As most updates are. Reading the changes of years takes seconds.
  def test_an_update_that_makes_the_same_facts_opens_from_there_and_looks_whether_it_can_show_them
    with_checkpoint
    head, *rest = @whole.lines
    File.binwrite(path, [Journal.line({ **JSON.parse(Journal.text(head)), "reader" => "the version before" }), *rest].join)
    open_again

    assert_equal [2, nil], [@book.facts[ORDER]["tiers"], @book.fresh]
    assert @book.prepare
    nil while @book.prepare
    open_again

    assert_equal [2, []], [@book.facts[ORDER]["tiers"], @book.fresh]
    refute @book.prepare
    assert_equal 0, read_as_it_opens
  end

  # A change elsewhere could otherwise make other facts, and an update would go on with those of before.
  def test_facts_are_made_by_no_other_code_than_what_a_checkpoint_goes_by
    with_checkpoint
    write(message: "Farewell")
    @book.close
    @book = nil
    script = <<~RUBY
      require ARGV[0]
      facts, ids, later = Bakery::Journal.open(ARGV[1]).known
      later.each { |change| facts.take(change) }
      puts facts[%w[order o1]]["message"], ids.include?("none")
      puts $LOADED_FEATURES.grep(%r{/lib/(?:bakery|storage|adapters|main)/}).sort
    RUBY
    lib = File.expand_path("../lib", __dir__)
    message, included, *files = Open3.capture2e(RbConfig.ruby, "-e", script, File.join(lib, "storage/journal"), @folder).first.lines(chomp: true)

    assert_equal %w[Farewell false], [message, included]
    assert_equal Dir[Checkpoint::MAKES].sort, files - %w[not_kept opening/boundary].map { |name| File.join(lib, "bakery/#{name}.rb") }
  end

  # The checksum of all that the checkpoint is about finds it, and the lines say where it is.
  def test_damage_in_the_journal_is_found_wherever_it_is
    with_checkpoint
    write(message: "Farewell")
    write(message: "Adieu")
    @book.close
    @book = nil
    whole = File.binread(path(Journal::NAME))
    [20, 200, whole.index("Farewell"), whole.index("Adieu")].zip([1, 2, 4, 5]).each do |place, line|
      File.binwrite(path(Journal::NAME), whole.dup.tap { |bytes| bytes.setbyte(place, bytes.getbyte(place) ^ 1) })

      assert_equal [line], assert_raises(Bakery::Damaged) { Journal.open(@folder) }.lines
    end
  end

  def test_a_change_that_was_cut_short_after_the_checkpoint_is_gone
    with_checkpoint
    @book.close
    File.write(path(Journal::NAME), "0000 cut", mode: "a")
    open_again
    write(tiers: 5)
    open_again

    assert_equal 5, @book.facts[ORDER]["tiers"]
  end

  def test_what_somebody_does_while_it_is_made_begins_it_anew
    open_again
    write(notes: LONG, tiers: 1)
    2.times { @book.prepare }
    write(tiers: 2)

    refute_path_exists "#{path}.new"
    nil while @book.prepare

    assert_equal 0, read_as_it_opens
    @book = nil
    open_again

    assert_equal 2, @book.facts[ORDER]["tiers"]
  end

  def test_a_bakery_that_is_closed_while_it_is_made_leaves_nothing_of_it
    open_again
    write(notes: LONG)
    @book.prepare
    @book.close
    @book = nil

    assert_equal [Journal::NAME], Dir.children(@folder)
  end

  # A limit on the size of a file stops a write in the middle, as a full disk does.
  def test_a_full_disk_leaves_the_bakery_without_one
    script = <<~RUBY
      require ARGV[0]
      trap(:XFSZ, "IGNORE")
      book = Bakery::Book.new(Bakery::Journal.open(ARGV[1]))
      book.write("Note", { ["order", "a"] => { "notes" => "x" * Bakery::Checkpoint::WORTH } })
      Process.setrlimit(:FSIZE, 500_000)
      nil while book.prepare
      puts Dir.children(ARGV[1])
    RUBY
    out, status = Open3.capture2e(RbConfig.ruby, "-e", script, File.expand_path("../lib/storage/book", __dir__), @folder)

    assert_predicate status, :success?, out
    assert_equal "#{Journal::NAME}\n", out
  end

  def test_a_customer_who_is_forgotten_is_in_none
    folder = Bakery::Folder.new(@folder)
    records = folder.records
    BakeryParts.beginning(records).call
    order = OrderParts.take(records, history: FakeHistory.new).call(customer: Bakery::Customer.new(name: "Ansel Birch"), notes: LONG, allergy_free: true)
    nil while folder.prepare
    records.write("Note", { ["order", order] => { "notes" => "#{LONG} for Ansel Birch" } })
    on_disk = -> { Dir[File.join(@folder, "**", "*")].select { |file| File.file?(file) && File.binread(file).include?("Ansel Birch") }.map { |file| File.basename(file) }.sort }
    # Another one is on its way, and has their name by now.
    nil until on_disk.call.include?(File.basename("#{path}.new")) || !folder.prepare

    assert_equal [path, "#{path}.new", path(Journal::NAME)].map { |file| File.basename(file) }.sort, on_disk.call
    Forgotten.call(records, folder, OnRecord.order(records, order).customer.id)

    assert_empty on_disk.call
  ensure
    folder&.close
  end
end
