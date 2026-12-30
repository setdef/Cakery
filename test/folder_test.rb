# frozen_string_literal: true

# What an owner can do with all that the bakery keeps: photos, copies, and forgetting.
require "minitest/autorun"
require "open3"
require "rbconfig"
require "tmpdir"
require_relative "forgotten"
require_relative "pantry_parts"
require_relative "support/known_bugs"
require_relative "fake_history"
require_relative "worded"
require_relative "written_down"
require_relative "on_record"
require_relative "bakery_parts"
require_relative "order_parts"
require_relative "../lib/main/core"

class FolderTest < Minitest::Test
  include Worded

  include WrittenDown

  Folder = Bakery::Folder
  Journal = Bakery::Journal

  def setup
    @place = Dir.mktmpdir
    @home = File.join(@place, "Bakery")
    @copy = File.join(@place, "Copy")
    @history = FakeHistory.new
  end

  def teardown
    @folder&.close
    FileUtils.remove_entry(@place)
  end

  # Opens the bakery, as the app does when it starts.
  def open_again
    @folder&.close
    @folder = nil
    @folder = Folder.new(@home)
    @records = @folder.records
    BakeryParts.beginning(@records).call if BakeryParts.beginning(@records).new?
  end

  def close
    @folder.close
    @folder = nil
  end

  # As a screen does, which has turns for somebody between.
  def finish(work) = (nil while work.go_on)
  def copy = finish(@folder.copy_to(@copy))
  def bring_back(&) = finish(Folder.bring_back(@copy, @home, &))
  def on_its_way = File.join(@home, Bakery::ComingBack::FOLDER)

  def take_order(name) = edit(OrderParts.take(@records, history: @history).call(customer: Bakery::Customer.new(name:), allergy_free: true))
  def edit(number) = OrderParts::OneOrder.new(@records, number, history: @history)
  def names = @records.orders.all.map { |order| order.customer.name }.sort
  def everything_on_disk = Dir[File.join(@home, "**", "*")].select { |path| File.file?(path) }.sort.map { |path| [path, File.binread(path)] }

  def test_all_that_somebody_entered_is_there_tomorrow
    open_again
    order = take_order("Ansel Birch")
    order.change_cake(tiers: 3, message: "Félicitations")
    order.change(paid: true)
    PantryParts.stock(@records, history: @history).restock("Flour", 40)
    BakeryParts.set_up(@records, history: @history).rename("Crumb & Co.")
    order.advance
    before = [@records.orders.all, @records.customers.all, @records.shelves.pantry.on_shelf("Flour"), OnRecord.oven(@records).batches.map(&:id), @records.settings.name]
    open_again

    assert_equal before, [@records.orders.all, @records.customers.all, @records.shelves.pantry.on_shelf("Flour"), OnRecord.oven(@records).batches.map(&:id), @records.settings.name]
  end

  def test_a_photo_stays_with_its_order_wherever_the_folder_goes
    open_again
    order = take_order("Ansel Birch")
    order.add_photo("a picture")
    close
    File.rename(@home, "#{@home} Moved")
    @home += " Moved"
    open_again

    assert_equal "a picture", edit(order.id).photo
  end

  def test_a_folder_with_years_of_orders_takes_long_to_open
    refute Folder.takes_long?(@home)
    open_again

    refute Folder.takes_long?(@home)
    File.truncate(File.join(@home, Journal::NAME), Folder::LONG + 1)

    assert Folder.takes_long?(@home)
  end

  def test_undo_finds_a_photo_again
    open_again
    order = take_order("Ansel Birch")
    order.add_photo("one")
    order.add_photo("two")
    @history.undo

    assert_equal "one", order.photo
    order.change(photo: nil)

    assert_nil order.photo
    refute_predicate order, :photo_to_come?
    @history.undo
    order.cancel
    @history.undo

    assert_equal "one", order.photo
  end

  def test_a_photo_that_another_device_has_is_still_to_come
    open_again
    order = take_order("Ansel Birch")
    name = order.add_photo("a picture").then { order.order.photo }
    File.delete(File.join(@home, "Photos", name))

    assert_predicate order, :photo_to_come?
    assert_equal [name], OnRecord.photos_to_come(@records)
    @records.photos.put("a picture")

    assert_equal ["a picture", []], [order.photo, OnRecord.photos_to_come(@records)]
  end

  # A folder that nobody may write to stops a photo, as a full disk does.
  def test_what_can_not_be_kept_is_said_and_all_is_as_it_was
    open_again
    order = take_order("Ansel Birch")
    heard = []
    @records.bell.watch { |what| heard << what }
    File.chmod(0o500, @home)

    assert_raises(Bakery::NotKept) { @folder.forget("Forget Customer", [["order", order.order.id]]) }
    @records.when_not_kept { |error| heard << error.reason }
    Forgotten.call(@records, @folder, order.order.customer.id)

    assert_equal %i[orders not_saved], heard
    assert_equal ["Ansel Birch"], names
  ensure
    File.chmod(0o700, @home)
  end

  # Whoever brought them can then bring all of them again.
  def test_of_changes_from_elsewhere_that_do_not_all_fit_none_is_taken_in
    open_again
    close
    script = <<~RUBY
      require ARGV[0]
      trap(:XFSZ, "IGNORE")
      phone = Bakery::Book.new
      3.times { |n| phone.write("Name", { ["customer", n.to_s] => { "here" => true, "name" => "Fern" * 100 } }) }
      records = Bakery::Folder.new(ARGV[1]).records
      records.when_not_kept { puts "said to somebody who did nothing" }
      limit = Process.getrlimit(:FSIZE)
      Process.setrlimit(:FSIZE, File.size(File.join(ARGV[1], Bakery::Journal::NAME)) + 700, limit.last)
      records.receive(phone.changes) rescue puts($!.class, records.customers.all.size)
      Process.setrlimit(:FSIZE, *limit)
      records.receive(phone.changes)
      puts records.customers.all.size, records.changes.count
    RUBY
    out, = Open3.capture2e(RbConfig.ruby, "-e", script, File.expand_path("../lib/main/core", __dir__), @home)

    assert_equal "Bakery::NotKept\n0\n3\n4\n", out
  end

  # A limit on the size of a file stops a write in the middle, as a full disk does.
  def test_a_photo_and_a_copy_that_do_not_fit_are_refused_and_leave_nothing
    open_again
    order = take_order("Ansel Birch")
    order.add_photo("small")
    close
    script = <<~RUBY
      require ARGV[0]
      trap(:XFSZ, "IGNORE")
      folder = Bakery::Folder.new(ARGV[1])
      edit = OrderParts::OneOrder.new(folder.records, 1, history: nil)
      Process.setrlimit(:FSIZE, 1000)
      [-> { edit.add_photo("large" * 1000) }, -> { folder.copy_to(ARGV[2]).then { |work| nil while work.go_on } }].each { |act| act.call rescue puts($!.class) }
      puts edit.photo
    RUBY
    out, = Open3.capture2e(RbConfig.ruby, "-e", script, File.expand_path("order_parts", __dir__), @home, @copy)

    assert_equal "Bakery::NotKept\nBakery::NotKept\nsmall\n", out
    refute Folder.here?(@copy)
    assert_empty Dir[File.join(@place, "**", "*.new")]
  end

  def test_the_name_of_a_photo_reaches_no_other_file
    open_again
    name = "../#{Journal::NAME}"

    assert_equal [nil, 0, false], [@records.photos[name], @records.photos.size(name), @records.photos.damaged?(name)]
    @records.photos.delete(name)

    assert_path_exists File.join(@home, Journal::NAME)
    assert_raises(ArgumentError) { @records.photos.receive(name, "a picture") }
  end

  # Another device can send such an order, and anybody a copy with one.
  def test_a_bakery_opens_and_is_copied_whatever_an_order_calls_its_photo
    open_again
    order = take_order("Ansel Birch")
    [5, "nonsense", ["nonsense"]].each do |name|
      @folder.book.write("Change Order", { ["order", order.id] => { "photo" => name, "photos_gone" => [name] } })
      copy
      bring_back { close }
      open_again

      assert_equal [["Ansel Birch"], nil, true], [names, edit(order.id).photo, edit(order.id).photo_to_come?], name.inspect
      FileUtils.rm_rf(@copy)
    end
  end

  def test_a_copy_brings_everything_back_and_what_it_replaces_is_set_aside
    open_again
    take_order("Ansel Birch").add_photo("a picture")
    copy
    take_order("Too Late")
    close
    journal = File.binread(File.join(@home, Journal::NAME))
    bring_back
    open_again

    assert_equal ["Ansel Birch"], names
    assert_equal "a picture", edit(@records.orders.all.first.id).photo
    assert_equal [journal], Dir[File.join(@home, Folder::ASIDE, "*")].map { |path| File.binread(path) }
  end

  def test_a_copy_can_be_brought_back_to_an_empty_device
    test_a_copy_brings_everything_back_and_what_it_replaces_is_set_aside
    @home = File.join(@place, "New")
    bring_back
    open_again

    assert_equal ["Ansel Birch"], names
  end

  def test_a_copy_has_the_bakery_as_it_was_when_somebody_chose_it
    open_again
    take_order("Ansel Birch").add_photo("a picture")
    work = @folder.copy_to(@copy)
    take_order("Too Late")
    finish(work)
    close
    @home = File.join(@place, "New")
    bring_back
    open_again

    assert_equal [["Ansel Birch"], "a picture"], [names, edit(@records.orders.all.first.id).photo]
  end

  def test_whoever_stops_the_making_of_a_copy_leaves_nothing_of_it
    open_again
    5.times { |at| take_order("Ansel Birch").add_photo("picture #{at}") }
    [0.0, 0.01, 0.9].each do |far|
      work = @folder.copy_to(@copy)
      nil while work.done < far && work.go_on(0)

      assert_path_exists @copy if far.positive?
      work.stop

      refute_path_exists @copy
    end
  end

  def test_what_is_in_the_place_of_a_copy_stays
    open_again
    FileUtils.mkdir_p(@copy)
    File.write(File.join(@copy, "notes"), "words")

    assert_raises(Bakery::NotKept) { copy }
    assert_equal ["notes"], Dir.children(@copy)
  end

  # The bakery with one order, and a copy of it from when it had another one with a photo.
  def with_a_copy
    open_again
    take_order("Ansel Birch").add_photo("a picture")
    copy
    @home = File.join(@place, "Other")
    open_again
    take_order("Wren Vale")
  end

  def test_the_bakery_is_open_until_the_copy_takes_its_place
    with_a_copy
    closed = 0
    work = Folder.bring_back(@copy, @home) do
      closed += 1
      close
    end
    take_order("Meanwhile")
    turns = 0
    turns += 1 while work.go_on(0) && closed.zero?

    assert_operator turns, :>, 3
    assert_equal 1, closed
    aside = Dir[File.join(@home, Folder::ASIDE, "*")]

    assert_equal [1, true], [aside.size, File.read(aside.first).include?("Meanwhile")]
    open_again

    assert_equal ["Ansel Birch"], names
  end

  # Right before the bakery is replaced.
  class Replacing < StandardError; end

  # How far a copy gets, step by step, until the bakery would be replaced.
  def steps_until_replaced
    work = Folder.bring_back(@copy, @home) { raise Replacing }
    far = [work.done]
    loop do
      work.go_on(0)
      far |= [work.done]
    rescue Replacing
      return far
    end
  end

  def test_whoever_stops_a_copy_on_its_way_has_the_bakery_as_it_was
    with_a_copy
    3.times { |at| Folder.photos(@copy).put("picture #{at}") }
    before = everything_on_disk
    steps = steps_until_replaced

    assert_equal before, everything_on_disk
    assert_operator steps.size, :>, 5
    steps.each do |far|
      work = Folder.bring_back(@copy, @home) { flunk("it was replaced") }
      nil while work.done < far && work.go_on(0)
      work.stop

      assert_equal before, everything_on_disk, "after #{far}"
    end
    take_order("Afterwards")

    assert_equal ["Afterwards", "Wren Vale"], names
  end

  # Brings the copy back in another Ruby, which ends right before one of the things that it does to a file,
  # the first of them and then each later one. The block gets how many it did, and whether it did all.
  # What is in a folder is deleted in one order and then in the other, since a drive can have either. With
  # `fault`, something goes wrong as the bakery is closed.
  def ended_at_each_step(fault: false)
    close
    kept = "#{@home} Kept"
    FileUtils.cp_r(@home, kept)
    script = <<~RUBY
      require ARGV[0]
      steps = ARGV[1].to_i
      step = -> { Process.kill(:KILL, Process.pid) if (steps -= 1).negative? }
      watch = Module.new { %i[rename link delete unlink open binwrite].each { |name| define_method(name) { |*all, **more, &block| step.call; super(*all, **more, &block) } } }
      File.singleton_class.prepend(watch)
      order = Module.new { define_method(:children) { |*all, **more| super(*all, **more).sort.then { |names| ARGV[4] == "true" ? names.reverse : names } } }
      Dir.singleton_class.prepend(order)
      begin
        work = Bakery::Folder.bring_back(ARGV[2], ARGV[3]) { raise "a fault" if ARGV[5] == "true" }
        nil while work.go_on
      rescue RuntimeError
      end
      puts "done"
    RUBY
    [false, true].each do |backward|
      (0..).each do |steps|
        FileUtils.rm_rf(@home)
        FileUtils.cp_r(kept, @home)
        said, = Open3.capture2e(RbConfig.ruby, "-e", script, File.expand_path("../lib/main/core", __dir__), steps.to_s, @copy, @home, backward.to_s, fault.to_s)
        open_again
        yield "after #{steps} steps#{', backward' if backward}", said == "done\n"
        close
        break if said == "done\n"
      end
    end
  end

  # What there is once somebody opened the bakery again: its orders, their photos, and every photo.
  def whole = [names, @records.orders.all.filter_map { |order| edit(order.id).photo }, photos.size, Dir.exist?(on_its_way)]
  OLD = [["Wren Vale"], [], 0, false].freeze
  NEW = [["Ansel Birch"], ["a picture"], 1, false].freeze

  def test_the_end_of_the_program_at_any_step_leaves_one_whole_bakery
    with_a_copy
    found = []
    ended_at_each_step do |step, done|
      assert_includes [OLD, NEW], whole, step
      found << (whole == NEW)
      assert_operator Dir[File.join(@home, Folder::ASIDE, "*")].size, :>=, 1, step if found.last
      next unless done

      assert_operator found.count(true), :>, 1, "it never ended between the exchange and the end"
      assert_equal found.partition(&:!).flatten, found
      found.clear
    end
  end

  # A copy that is all there and never took the bakery's place mustn't look like one that did.
  def test_nothing_of_a_copy_that_was_given_up_on_at_the_very_end_gets_into_the_bakery
    with_a_copy
    ended_at_each_step(fault: true) { |step, _done| assert_equal OLD, whole, step }
  end

  # A bakery hears from another device that somebody is to be forgotten, while a copy with their words is
  # on its way.
  def test_whoever_is_forgotten_while_a_copy_is_on_its_way_stays_forgotten
    open_again
    order = take_order("Ansel Birch")
    order.add_photo("a face")
    copy
    work = Folder.bring_back(@copy, @home) { close }
    nil until File.exist?(File.join(on_its_way, "#{Bakery::ComingBack::READY}.new")) || !work.go_on(0)
    forget(order)
    finish(work)

    assert_empty(everything_on_disk.select { |_, text| text.include?("Ansel") }.map(&:first))
    open_again

    assert_equal [["Forgotten Customer"], []], [names, photos]
  end

  # The bakery took the photo off the second order after the copy was made, so forgetting the first
  # customer deletes it there, once the copy has passed it over as one that the bakery has.
  bug "A photo that two orders of a copy have is lost to the second when the customer of the first is forgotten while the copy comes back",
      :test_a_photo_that_another_order_of_a_copy_has_stays_when_somebody_is_forgotten_while_it_comes_back
  def test_a_photo_that_another_order_of_a_copy_has_stays_when_somebody_is_forgotten_while_it_comes_back
    open_again
    first, second = ["Ansel Birch", "Wren Vale"].map { |name| take_order(name).tap { |order| order.add_photo("a cake") } }
    copy
    second.change(photo: nil)
    work = Folder.bring_back(@copy, @home) { close }
    nil until File.exist?(File.join(on_its_way, "#{Bakery::ComingBack::READY}.new")) || !work.go_on(0)
    forget(first)
    finish(work)
    open_again

    assert_equal "a cake", edit(second.id).photo
  end

  # What anybody can make at no cost: a file of a gigabyte with no end of a line in it. The app on an
  # iPhone is ended once it has some 2 GB.
  bug "A copy whose journal is a line of a gigabyte is read into memory whole before it is refused",
      :test_a_copy_with_more_in_it_than_any_bakery_has_is_refused_without_reading_it_into_memory
  def test_a_copy_with_more_in_it_than_any_bakery_has_is_refused_without_reading_it_into_memory
    FileUtils.mkdir_p(@copy)
    File.open(File.join(@copy, Journal::NAME), "wb") { |file| file.truncate(1 << 30) }
    script = <<~RUBY
      require ARGV[0]
      begin
        work = Bakery::Folder.bring_back(ARGV[1], ARGV[2]) { abort "it replaced the bakery" }
        nil while work.go_on
      rescue Bakery::CannotOpen
        puts "refused"
      end
    RUBY
    out, status = Open3.capture2e("/usr/bin/time", "-l", RbConfig.ruby, "-e", script, File.expand_path("../lib/main/core", __dir__), @copy, @home)
    most = out[/(\d+)\s+maximum resident set size/, 1].to_i

    assert status.success? && out.start_with?("refused\n"), out
    assert_operator most >> 20, :<, 512, "MB of memory at most"
  end

  def test_a_change_that_forgets_is_in_the_bakery_once_however_often_a_copy_comes_back
    open_again
    forget(take_order("Ansel Birch"))
    count = @folder.book.changes.count
    copy
    close
    2.times { bring_back }
    open_again

    assert_equal count, @folder.book.changes.count
  end

  # An owner can keep copies where nobody may write.
  def test_a_copy_is_only_read
    with_a_copy
    journal = File.join(@copy, Journal::NAME)
    File.write(journal, "half a cha", mode: "a")
    before = File.binread(journal)
    File.chmod(0o400, journal)
    close
    bring_back
    open_again

    assert_equal [["Ansel Birch"], before], [names, File.binread(journal)]
  end

  # A damaged bakery, which nobody has open, and a copy on its way into its place, whose photo is there.
  def with_a_copy_on_its_way
    with_a_copy
    close
    File.write(File.join(@home, Journal::NAME), "?\n", mode: "a")
    work = Folder.bring_back(@copy, @home)
    nil until Dir[File.join(on_its_way, "Photos", "*")].any? || !work.go_on(0)
    work
  end

  # As when iCloud wakes the app for it, or somebody starts the app twice.
  def test_another_look_at_a_damaged_bakery_takes_nothing_from_the_copy_on_its_way
    work = with_a_copy_on_its_way

    assert_raises(Bakery::Damaged) { Folder.new(@home) }
    finish(work)
    open_again

    assert_equal NEW, whole
  end

  def test_two_copies_never_come_back_at_once
    work = with_a_copy_on_its_way

    assert_equal :another_comes_back, assert_raises(Bakery::InUse) { bring_back }.reason
    finish(work)
    open_again

    assert_equal NEW, whole
  end

  # Otherwise somebody who has waited for years of orders waits as long again.
  def test_a_large_copy_brings_along_what_lets_it_open_quickly
    open_again
    take_order("Ansel Birch").change(notes: "x" * Bakery::Checkpoint::WORTH)
    copy
    close
    @home = File.join(@place, "New")
    bring_back
    journal = Journal.open(@home)

    assert_equal 0, journal.known.last.count
    journal.close
    open_again

    assert_equal ["Ansel Birch"], names
  end

  def test_a_damaged_copy_replaces_nothing
    open_again
    take_order("Ansel Birch")
    copy
    close
    File.open(File.join(@copy, Journal::NAME), "r+b") { |file| file.pwrite("?", 200) }
    before = everything_on_disk

    assert_raises(Bakery::Damaged) { bring_back }
    assert_equal before, everything_on_disk
  end

  # As on a drive that somebody took out while it still wrote.
  def test_a_copy_whose_photos_are_all_empty_files_brings_back_the_orders
    with_a_copy
    Dir[File.join(@copy, "Photos", "*")].each { |file| File.truncate(file, 0) }
    close
    bring_back
    open_again

    assert_equal [["Ansel Birch"], 1], [names, OnRecord.photos_to_come(@records).size]
  end

  # The app offers a copy for just such a bakery.
  def test_a_copy_takes_the_place_of_a_bakery_whose_forgetting_makes_no_sense
    with_a_copy
    close
    text = '{"act":"Forget Customer","set":[["customer","1",{"forgotten":[true]}]]}'
    File.write(File.join(@home, Journal::NAME), format("%08x %s\n", Zlib.crc32(text), text), mode: "a")

    assert_raises(Bakery::NotUnderstood) { Folder.new(@home) }
    bring_back
    open_again

    assert_equal ["Ansel Birch"], names
  end

  def test_a_copy_that_nobody_may_read_says_so
    with_a_copy
    before = everything_on_disk
    File.chmod(0, @copy)

    assert_match(/\Acopy_not_opened: Permission denied/, assert_raises(Bakery::CannotOpen) { bring_back }.message)
    assert_equal before, everything_on_disk
  ensure
    File.chmod(0o700, @copy)
  end

  def test_a_folder_with_no_copy_in_it_replaces_nothing
    open_again
    take_order("Ansel Birch")
    close
    before = everything_on_disk
    FileUtils.mkdir_p(@copy)

    assert_raises(Bakery::CannotOpen) { bring_back }
    assert_equal before, everything_on_disk
  end

  def test_after_damage_the_bakery_goes_on_with_what_can_be_read
    open_again
    take_order("Ansel Birch")
    take_order("Odd One Out")
    take_order("Wren Vale")
    close
    path = File.join(@home, Journal::NAME)
    damaged = File.binread(path).sub("Odd One Out", "Odd One 0ut")
    File.binwrite(path, damaged)

    assert_raises(Bakery::Damaged) { open_again }
    Folder.go_on_without_damage(@home)
    open_again

    assert_equal ["Ansel Birch", "Wren Vale"], names
    assert_equal [damaged], Dir[File.join(@home, Folder::ASIDE, "*")].map { |file| File.binread(file) }
  end

  # Each line of it is whole, and says something that no version of the app writes.
  def strange_journal(path)
    changes = [Bakery::Change.new(id: "x-1", at: 1, act: "New Order", writes: { %w[order o1] => { "here" => Bakery::Write.new(true, []), "number" => Bakery::Write.new(1, []) } })]
    Journal.write(File.join(path, Journal::NAME), changes)
    File.binread(File.join(path, Journal::NAME))
  end

  def test_a_file_that_nobody_can_make_sense_of_stays_and_says_so
    before = strange_journal(@home)
    2.times { assert_raises(Bakery::NotUnderstood) { Folder.new(@home).records } }

    assert_equal before, File.binread(File.join(@home, Journal::NAME))
    Folder.begin_anew(@home)
    open_again

    assert_empty names
    assert_equal [before], Dir[File.join(@home, Folder::ASIDE, "*")].map { |file| File.binread(file) }
  end

  def test_an_hour_that_no_day_has_is_found_as_the_bakery_opens
    open_again
    number = take_order("Ansel Birch").order.id
    strange = Bakery::Change.new(id: "x-1", at: Time.now.to_i * 2000, act: "Change Order", writes: { ["order", number] => { "pickup" => Bakery::Write.new("2027-03-11T25:00", []) } })
    changes = [*@folder.book.changes, strange]
    close
    Journal.write(File.join(@home, Journal::NAME), changes)

    assert_raises(Bakery::NotUnderstood) { Folder.new(@home).records }
  end

  def test_a_copy_that_nobody_can_make_sense_of_changes_nothing
    open_again
    take_order("Ansel Birch")
    close
    strange_journal(@copy)

    assert_raises(Bakery::NotUnderstood) { bring_back }
    open_again

    assert_equal ["Ansel Birch"], names
  end

  # What a bakery begins with is one change, which the others build on.
  def test_a_bakery_that_lost_its_beginning_says_what_is_missing_and_gets_it_back
    open_again
    take_order("Ansel Birch")
    write_flavor(@records, @history, name: "Plum", takes: { "flour" => 1 })
    close
    path = File.join(@home, Journal::NAME)
    File.binwrite(path, File.binread(path).sub("Open the Bakery", "0pen the Bakery"))
    Folder.go_on_without_damage(@home)
    open_again

    assert_equal [["Vanilla"], ["Plum"], []], [@records.orders.all.first.cake.flavors, @records.flavors.all.map(&:name), @records.shelves.pantry.ingredients]
    assert_equal ["Nobody has said what a tier of Vanilla takes, so the pantry can’t count it."], warnings_of(edit(1))
    BakeryParts.beginning(@records, history: @history).put_back

    assert_equal [6, 9, []], [@records.flavors.all.size, @records.shelves.pantry.ingredients.size, warnings_of(edit(1))]
  end

  # Another Ruby is ended while it exchanges the journals, at a moment that differs each time.
  def test_the_end_of_the_program_while_a_copy_comes_back_leaves_one_of_the_two
    open_again
    take_order("Ansel Birch")
    copy
    take_order("Wren Vale")
    close
    script = "require ARGV[0]; puts; $stdout.flush; loop { work = Bakery::Folder.bring_back(ARGV[1], ARGV[2]); nil while work.go_on }"
    10.times do
      Open3.popen2(RbConfig.ruby, "-e", script, File.expand_path("../lib/main/core", __dir__), @copy, @home) do |_, out, program|
        out.gets
        sleep(rand * 0.03)
        Process.kill(:KILL, program.pid)
      end
      open_again

      assert_includes [["Ansel Birch"], ["Ansel Birch", "Wren Vale"]], names
    end
  end

  def forget(order) = Forgotten.call(@records, @folder, order.order.customer.id)

  def test_a_customer_who_is_forgotten_is_nowhere_on_the_disk
    open_again
    take_order("Wren Vale")
    order = take_order("Ansel Birch")
    order.change_customer(phone: "555-0177", allergies: ["Nuts"])
    order.change_cake(message: "To My Fern")
    order.change(notes: "Call Fern", paid: true)
    order.add_photo("a face")
    copy
    close
    bring_back
    open_again
    price = edit(order.id).order.price
    forget(edit(order.id))

    ["Ansel Birch", "555-0177", "Fern", "a face"].each { |words| assert_empty(everything_on_disk.select { |_, text| text.include?(words) }, words) }
    open_again

    assert_equal ["Forgotten Customer", price, price], edit(order.id).order.then { |one| [one.customer.name, one.price, one.received] }
    assert_equal ["Wren Vale"], @records.customers.all.map(&:name)
  end

  def test_a_copy_from_before_does_not_bring_back_whoever_was_forgotten
    open_again
    order = take_order("Ansel Birch")
    copy
    forget(order)
    close
    bring_back

    assert_empty(everything_on_disk.select { |path, text| text.include?("Ansel") && !path.include?("Copy") })
    open_again

    assert_equal ["Forgotten Customer"], names
  end

  def test_other_devices_forget_too_and_so_do_changes_that_arrive_late
    open_again
    order = take_order("Ansel Birch")
    phone = Bakery::Book.new
    phone.receive(@records.changes)
    phone.write("Change of Name", { ["customer", order.order.customer.id] => { "name" => "Ansel Birch Jr." } })
    forget(order)
    @records.receive(phone.changes.to_a)
    phone.receive(@records.changes)

    [@records.changes, phone.changes].each { |changes| refute_includes changes.map(&:to_json_hash).to_s, "Ansel" }
    assert_equal "Forgotten Customer", order.order.customer.name
  end

  # What a device showed until it was opened again.
  def test_words_that_were_entered_as_somebody_forgot_the_customer_are_gone_at_once
    open_again
    order = take_order("Ansel Birch")
    phone = Bakery::Book.new
    phone.receive(@records.changes)
    phone.write("Change of Notes", { ["order", order.order.id] => { "notes" => "Call Fern" } })
    forget(order)
    phone.receive(@records.changes)

    assert_nil phone.facts[["order", order.order.id]]["notes"]
  end

  # The bakery on another device, in a folder of its own there, with the photos.
  def another_device
    phone = Folder.new(File.join(@place, "Phone"))
    phone.receive(@records.changes.to_a)
    OnRecord.photos_to_come(@records).each { |name| flunk("#{name} isn't here") }
    Dir.children(File.join(@home, "Photos")).each { |name| phone.receive_photo(name, @records.photos[name]) }
    phone
  end

  def photos(folder = @folder) = Dir.exist?(File.join(folder.path, "Photos")) ? Dir.children(File.join(folder.path, "Photos")) : []

  def test_every_photo_that_an_order_ever_had_is_forgotten_on_each_device
    open_again
    order = take_order("Ansel Birch")
    order.add_photo("a face")
    order.add_photo("another face")
    take_order("Wren Vale").add_photo("a cake")
    phone = another_device
    forget(order)
    phone.receive(@records.changes.to_a)

    assert_equal [[Bakery::Photos.name("a cake")]] * 2, [photos, photos(phone)]
    phone.receive_photo(Bakery::Photos.name("a face"), "a face")
    assert_equal 1, photos(phone).size
  ensure
    phone&.close
  end

  def test_a_photo_that_somebody_else_has_too_stays
    open_again
    order = take_order("Ansel Birch")
    [order, take_order("Wren Vale")].each { |one| one.add_photo("a cake") }
    forget(order)

    assert_equal [Bakery::Photos.name("a cake")], photos
  end

  def test_a_copy_from_before_does_not_bring_back_a_photo_that_was_forgotten
    open_again
    order = take_order("Ansel Birch")
    order.add_photo("a face")
    copy
    forget(order)
    close
    bring_back
    open_again

    assert_empty photos
  end

  def test_an_owner_who_gives_the_device_away_leaves_nothing
    open_again
    take_order("Ansel Birch")
    close
    Folder.erase(@home)

    refute_path_exists @home
  end

  def test_the_sample_goes_in_one_step_and_what_somebody_entered_stays
    @folder = Folder.new(@home)
    @records = @folder.records

    assert BakeryParts.beginning(@records).new?
    Bakery::Sample.visit(@records, Date.new(2027, 3, 1))
    imogen = @records.customers.all.find { |customer| customer.name == "Imogen Vale" }
    number = OrderParts.take(@records, history: @history).call(customer: imogen, allergy_free: true)
    take_order("Ansel Birch")
    sample = BakeryParts.sample(@records, history: @history)
    sample.call

    assert_equal ["Ansel Birch", "Imogen Vale"], names
    assert_equal ["Ansel Birch", "Imogen Vale"], @records.customers.all.map(&:name)
    refute_predicate sample, :any?
    assert OnRecord.stands?(@records, number)
    @history.undo

    assert_equal 13, @records.orders.all.size
  end
end
