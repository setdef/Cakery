# frozen_string_literal: true

# One bakery on several devices, through an iCloud that needs no network.
require "minitest/autorun"
require "tmpdir"
require_relative "forgotten"
require_relative "sharing_device"
require_relative "worded"
require_relative "on_record"
require_relative "order_parts"

class SharingTest < Minitest::Test
  include Worded

  # The program ends.
  class PowerCut < StandardError; end

  # Says when something is about to be written and when it was, and leaves out the wait for
  # the drive, which journal_test.rb is about.
  module Writing
    class << self
      attr_accessor :trouble
    end

    def sync(_file) = nil
    %i[note place= receive_photo receive].each do |name|
      define_method(name) do |*arguments|
        Writing.trouble&.call
        super(*arguments).tap { Writing.trouble&.call }
      end
    end
  end
  Bakery::Journal.singleton_class.prepend(Writing)
  [Bakery::Ledger, Bakery::Folder].each { |kept| kept.prepend(Writing) }

  def setup
    @place = Dir.mktmpdir
    @cloud = FakeCloud.new
    @devices = []
  end

  def teardown
    @devices.each { |device| device.folder.close }
    FileUtils.remove_entry(@place)
  end

  def device(name, **) = SharingDevice.new(@cloud, File.join(@place, name), **).tap { |one| @devices << one }
  def mac = @mac ||= device("Mac").begin
  def phone = @phone ||= device("Phone").begin

  # Each device looks until none has something for another.
  def share = 3.times { [mac, phone].each(&:look) }

  # What the phone says to each who asked for what is new, after something happens to it.
  def heard_of_a_look
    mac.take_order("Ansel Birch")
    share
    yield
    heard = []
    phone.sharing.look_again(at_once: true) { heard << phone.kind }
    phone.run
    heard
  end

  def assert_alike
    assert_equal %i[shared shared], [mac.kind, phone.kind]
    assert_equal(*[mac, phone].map { |one| one.records.orders.all.sort_by(&:id) })
    assert_equal(*[mac, phone].map { |one| one.records.customers.all.sort_by(&:id) })
    assert_equal mac.ids.sort, phone.ids.sort
  end

  def test_an_order_and_its_photo_are_on_both_devices
    id = mac.take_order("Ansel Birch")
    mac.edit(id).add_photo("a picture")
    mac.run
    phone.edit(phone.take_order("Wren Vale")).take_payment(5_00)
    share

    assert_alike
    assert_equal ["Ansel Birch", "Wren Vale"], phone.names
    assert_equal "a picture", phone.edit(id).photo
  end

  def test_a_second_device_gets_the_bakery_and_can_take_an_order_meanwhile
    30.times { |n| mac.take_order("Customer #{n}") }
    mac.run
    new = device("Phone")
    new.cloud.soon { nil }
    new.cloud.trouble = -> { new.take_order("Meanwhile") if new.kind == :arriving && new.records.orders.all.size.between?(5, 20) && new.names.none?("Meanwhile") }
    new.run
    @phone = new

    assert new.there
    assert_equal %i[looking arriving], new.heard.uniq.first(2)
    assert_includes new.names, "Meanwhile"
    share

    assert_alike
    assert_equal 31, mac.records.orders.all.size
  end

  def test_a_bakery_with_nothing_in_it_is_nowhere_but_here
    mac
    look_around = device("Sample")
    look_around.run
    Bakery::Sample.visit(look_around.records)
    look_around.look

    assert_empty @cloud.accounts
    assert_equal %i[nothing_yet nothing_yet], [mac.kind, look_around.kind]
    refute device("New").tap(&:run).there
  end

  def test_the_sample_stays_and_what_was_entered_beside_it_goes
    looked = device("Mac")
    looked.run
    Bakery::Sample.visit(looked.records)
    imogen = looked.records.customers.all.find { |one| one.name == "Imogen Vale" }
    looked.edit(looked.records.orders.all.first.id).take_payment(1_00)
    OrderParts.take(looked.records, history: looked.history).call(customer: imogen, allergy_free: true)
    looked.run
    phone.run

    assert_equal ["Imogen Vale"], phone.names
    refute_includes @cloud.words, "Percival"
    refute_match(/"sample":\[true/, @cloud.words)
  end

  def test_what_two_devices_did_apart_is_all_there
    id = mac.take_order("Ansel Birch")
    share
    [mac, phone].each { |one| one.cloud.online = false }
    mac.edit(id).change_cake(tiers: 2)
    phone.edit(id).change(notes: "Call first")
    [mac, phone].each { |one| one.take_order("Of #{one.object_id}") }
    [mac, phone].each(&:run)

    assert_equal %i[leaving leaving], [mac.kind, phone.kind]
    [mac, phone].each { |one| one.cloud.online = true }
    share

    assert_alike
    assert_equal [2, "Call first"], OnRecord.order(mac.records, id).then { |order| [order.cake.tiers, order.notes] }
    assert_equal %w[1 2 2B], mac.records.orders.all.map(&:label).sort
  end

  # Nobody can tell then whether another device has something new.
  def test_a_network_that_goes_away_while_the_app_is_open_is_said_until_it_is_back
    mac.take_order("Ansel Birch")
    share
    phone.cloud.online = false
    phone.look

    assert_equal :unreachable, phone.kind
    phone.cloud.online = true
    phone.look

    assert_equal :shared, phone.kind
  end

  def test_whoever_is_forgotten_is_forgotten_in_icloud_and_on_the_other_device
    id = mac.take_order("Ansel Birch")
    mac.edit(id).add_photo("a face")
    share
    phone.cloud.online = false
    phone.edit(id).change(notes: "Fern called")
    customer = OnRecord.order(phone.records, id).customer
    another = OrderParts.take(phone.records, history: phone.history).call(customer:, allergy_free: true)
    phone.edit(another).change(notes: "Another for Fern")
    Forgotten.call(mac.records, mac.folder, OnRecord.order(mac.records, id).customer.id)
    mac.run

    refute_includes @cloud.words, "Ansel"
    refute_includes @cloud.words, "a face"
    phone.cloud.online = true
    share

    assert_alike
    %w[Ansel Fern].each { |word| refute_includes [@cloud.words, *mac.records.changes.map { |one| one.to_json_hash.to_s }, *phone.records.changes.map { |one| one.to_json_hash.to_s }].join, word }
    assert_empty Dir[File.join(@place, "*", "Photos", "*")]
    assert_equal ["Forgotten Customer"] * 2, mac.names
  end

  def test_without_an_account_the_bakery_is_whole_and_goes_to_icloud_later
    alone = device("Mac", owner: nil).begin
    alone.take_order("Ansel Birch")
    alone.run

    assert_equal [:nobody, ["Ansel Birch"]], [alone.kind, alone.names]
    alone.cloud.owner = "ada"
    alone.look
    phone.run

    assert_equal ["Ansel Birch"], phone.names
  end

  def test_signing_out_keeps_everything_and_signing_in_again_goes_on
    mac.take_order("Ansel Birch")
    share
    phone.cloud.owner = nil
    phone.look
    phone.take_order("Wren Vale")
    phone.open_again
    phone.run

    assert_equal [:signed_out, 1], phone.sharing.standing.then { |now| [now.kind, now.waiting] }
    phone.cloud.owner = "ada"
    share

    assert_alike
    assert_equal ["Ansel Birch", "Wren Vale"], mac.names
  end

  def test_two_accounts_never_mix_their_bakeries
    mac.take_order("Ansel Birch")
    share
    other = device("Other", owner: "bea").begin
    other.take_order("Of Bea")
    other.run
    phone.cloud.owner = "bea"
    [-> { phone.look }, -> { phone.open_again }].each do |act|
      act.call
      phone.take_order("Ours")
      phone.run

      assert_equal :stranger, phone.kind
      refute_includes phone.names, "Of Bea"
      assert_equal 1, @cloud.account("bea").records.count { |_, (_, text)| text.include?("order") }
    end
    phone.cloud.owner = "ada"
    share

    assert_alike
    assert_equal ["Ansel Birch", "Ours", "Ours"], mac.names
  end

  def test_an_owner_with_another_account_takes_the_bakery_there
    mac.take_order("Ansel Birch")
    mac.run
    mac.cloud.owner = "bea"
    mac.look
    mac.sharing.go_ahead
    mac.run

    assert_equal [:shared, 2], [mac.kind, @cloud.accounts.size]
    assert_equal(*%w[ada bea].map { |owner| @cloud.account(owner).records.except(Bakery::Outbox::MARK) })
  end

  def test_two_bakeries_that_began_apart_become_one_when_the_owner_says_so
    phone.cloud.online = false
    mac.take_order("Ansel Birch")
    mac.run
    phone.look
    phone.take_order("Wren Vale")
    phone.cloud.online = true
    phone.look

    assert_equal [:apart, ["Wren Vale"]], [phone.kind, phone.names]
    phone.sharing.go_ahead
    share

    assert_alike
    assert_equal ["Ansel Birch", "Wren Vale"], mac.names
  end

  def test_a_full_icloud_is_said_and_everything_goes_once_there_is_room
    mac.take_order("Ansel Birch")
    mac.run
    @cloud.account("ada").room = 0
    mac.take_order("Wren Vale")
    mac.run

    assert_equal [:full, 1], mac.sharing.standing.then { |now| [now.kind, now.waiting] }
    @cloud.account("ada").room = nil
    mac.sharing.look_again
    mac.run

    assert_equal :full, mac.kind
    mac.clock.pass(6)
    mac.sharing.look_again
    mac.run

    assert_equal :shared, mac.kind
  end

  # Why a list that somebody pulled down got nothing is what counts then.
  def test_a_full_icloud_that_cannot_be_reached_is_said_to_be_out_of_reach
    mac.take_order("Ansel Birch")
    mac.run
    @cloud.account("ada").room = 0
    mac.take_order("Wren Vale")
    mac.run
    mac.cloud.online = false
    mac.look

    assert_equal :unreachable, mac.kind
    mac.cloud.online = true
    mac.look

    assert_equal :full, mac.kind
  end

  def test_what_is_too_long_for_icloud_is_said_and_stays_and_the_rest_goes
    id = mac.take_order("Ansel Birch")
    mac.edit(id).change(notes: "x" * 1_000_000)
    mac.take_order("Wren Vale")
    share

    assert_equal [:stuck, 1], mac.sharing.standing.then { |now| [now.kind, now.stuck] }
    assert_equal ["Ansel Birch", "Wren Vale"], phone.names
    mac.open_again
    mac.run

    assert_equal :stuck, mac.kind
    assert_equal 1_000_000, OnRecord.order(mac.records, id).notes.size
  end

  def test_a_bakery_that_was_deleted_from_icloud_stays_here_and_goes_back_only_when_asked
    mac.take_order("Ansel Birch")
    share
    @cloud.delete("ada")
    mac.look
    mac.take_order("Wren Vale")
    mac.open_again
    mac.run

    assert_equal [:removed, ["Ansel Birch", "Wren Vale"]], [mac.kind, mac.names]
    assert_nil @cloud.account("ada")
    mac.sharing.go_ahead
    mac.run

    assert_equal :shared, mac.kind
    assert_equal ["Ansel Birch", "Wren Vale"], device("New").begin.names
  end

  # The phone was away meanwhile, and iCloud says nothing of it.
  def test_a_bakery_that_was_deleted_and_shared_again_gets_what_only_the_other_device_had
    mac.take_order("Ansel Birch")
    share
    [-> { phone.look }, -> { phone.open_again }].each do |act|
      phone.take_order("Before")
      phone.run
      @cloud.delete("ada")
      mac.look
      mac.sharing.go_ahead
      mac.run
      phone.take_order("After")
      act.call
      phone.run
      share

      assert_alike
    end
    assert_equal ["After", "After", "Ansel Birch", "Before", "Before"], mac.names
  end

  def test_another_bakery_in_the_place_of_the_deleted_one_is_mixed_with_this_one_only_when_asked
    phone.take_order("Ansel Birch")
    phone.run
    @cloud.delete("ada")
    other = device("Other").begin
    other.take_order("Wren Vale")
    other.run
    phone.look

    assert_equal [:apart, ["Ansel Birch"]], [phone.kind, phone.names]
    assert_equal ["Wren Vale"], other.names
  end

  # The owner said so on the other device, and says nothing on this one.
  def test_a_device_that_said_the_bakery_was_deleted_notices_when_another_shares_it_again
    mac.take_order("Ansel Birch")
    share
    @cloud.delete("ada")
    [mac, phone].each(&:look)
    phone.take_order("Wren Vale")

    assert_equal %i[removed removed], [mac.kind, phone.kind]
    mac.sharing.go_ahead
    mac.run
    share

    assert_alike
    assert_equal ["Ansel Birch", "Wren Vale"], mac.names
  end

  def test_only_a_device_without_the_bakery_says_that_it_is_on_its_way
    mac.take_order("Ansel Birch")
    share

    assert_includes phone.heard, :arriving
    phone.heard.clear
    @cloud.delete("ada")
    mac.look
    mac.sharing.go_ahead
    mac.run
    phone.look

    assert_equal :shared, phone.kind
    refute_includes phone.heard, :arriving
    assert_includes phone.heard, :catching_up
  end

  # iOS lets an app that nobody sees run until it says that it is done.
  def test_whoever_asks_for_what_is_new_hears_once_it_is_here_or_out_of_reach
    phone
    mac.take_order("Ansel Birch")
    mac.run
    heard = []
    phone.sharing.look_again(at_once: true) { heard << phone.names }

    assert_empty heard
    phone.run

    assert_equal [["Ansel Birch"]], heard
    phone.cloud.online = false
    phone.sharing.look_again(at_once: true) { heard << :unreachable }
    phone.run

    assert_equal [["Ansel Birch"], :unreachable], heard
    phone.cloud.online = true
    @cloud.delete("ada")
    phone.look
    phone.sharing.look_again(at_once: true) { heard << phone.kind }
    phone.run

    assert_equal :removed, heard.last
  end

  # A list that somebody pulled down spins until it hears, whatever becomes of the sharing.
  def test_whoever_asks_for_what_is_new_hears_that_the_bakery_was_deleted
    assert_equal [:removed], heard_of_a_look { @cloud.delete("ada") }
  end

  def test_whoever_asks_for_what_is_new_hears_that_another_account_has_the_device
    assert_equal [:stranger], heard_of_a_look { phone.cloud.owner = "bea" }
  end

  def test_whoever_asks_for_what_is_new_hears_that_the_sharing_stopped_over_a_fault
    assert_equal [:broken], heard_of_a_look { phone.cloud.trouble = -> { phone.sharing.failed(RuntimeError.new) if phone.kind != :broken } }
  end

  def test_whoever_asks_for_what_is_new_hears_while_two_bakeries_wait_to_become_one
    phone.take_order("Ansel Birch")
    phone.run
    @cloud.delete("ada")
    other = device("Other").begin
    other.take_order("Wren Vale")
    other.run
    phone.look
    heard = []
    2.times do
      phone.sharing.look_again(at_once: true) { heard << phone.kind }
      phone.run
    end

    assert_equal %i[apart apart], heard
  end

  # What iCloud has under a photo's name is something else.
  def test_a_photo_that_arrives_damaged_is_said_and_can_be_added_again
    id = mac.take_order("Ansel Birch")
    mac.edit(id).add_photo("a picture")
    mac.run
    @cloud.account("ada").records.each_value { |record| record[-1] = "a pic" if record.first == :photo }
    order = phone.edit(id)

    assert_equal [nil, false, true], [order.photo, order.photo_to_come?, order.photo_damaged?]
    assert_includes warnings_of(order).join, "photo"
    order.add_photo("a picture")

    assert_equal ["a picture", false, []], [order.photo, order.photo_damaged?, warnings_of(order)]
  end

  # An app that is signed for development sees another iCloud than one for distribution.
  def test_an_app_that_is_signed_for_another_environment_shares_everything_there
    mac.take_order("Ansel Birch")
    share
    distribution = FakeCloud.new
    [mac, phone].each { |one| one.open_again { one.move_to(distribution) } && one.run }
    share

    assert_alike
    assert_equal @cloud.words.scan("Ansel Birch"), distribution.words.scan("Ansel Birch")
    assert_equal ["Ansel Birch"], device("New").tap { |new| new.open_again { new.move_to(distribution) } }.begin.names
  end

  def test_a_bakery_that_was_deleted_while_the_app_was_closed_does_not_go_back_by_itself
    mac.take_order("Ansel Birch")
    share
    @cloud.delete("ada")
    mac.open_again
    mac.run

    assert_equal [:removed, nil], [mac.kind, @cloud.account("ada")]
  end

  # As an app leaves it that ends before it has written the mark.
  def test_a_bakery_without_a_mark_gets_one_from_whichever_device_is_first
    mac.take_order("Ansel Birch")
    share
    account = @cloud.account("ada")
    account.records.delete(Bakery::Outbox::MARK)
    account.log.delete(Bakery::Outbox::MARK)
    [mac, phone].each do |one|
      one.open_again { File.write(File.join(one.folder.path, "Sharing", "Notes"), File.read(File.join(one.folder.path, "Sharing", "Notes")).gsub(/^bakery .*\n/, "")) }
    end
    phone.take_order("Wren Vale")
    [mac, phone].each(&:run)
    share

    assert_alike
    assert_equal 1, account.log.count(Bakery::Outbox::MARK)
  end

  # A later version has kinds of things that this one never heard of.
  def test_what_a_later_version_shares_is_kept_and_passed_on
    mac.take_order("Ansel Birch")
    share
    text = JSON.generate({ "set" => [["box", "b1", { "size" => [12] }]], "act" => "Box", "id" => "new-1", "mood" => "Glad", "at" => 1 })
    @cloud.account("ada").then { |one| (one.records["new-1"] = [:change, text]) && (one.log << "new-1") }
    share
    phone.open_again
    share

    assert_alike
    assert_equal({ "size" => 12 }, phone.folder.book.facts[%w[box b1]])
    assert_equal text, @cloud.account("ada").records["new-1"].last
  end

  def test_what_this_version_can_not_read_is_said_and_fetched_again_by_one_that_can
    mac.take_order("Ansel Birch")
    share
    @cloud.account("ada").then { |one| (one.records["odd"] = [:change, "{"]) && (one.log << "odd") }
    mac.take_order("Wren Vale")
    share

    assert_equal [:strange, ["Ansel Birch", "Wren Vale"]], [phone.kind, phone.names]
    @cloud.account("ada").records["odd"] = [:change, JSON.generate({ "id" => "odd", "at" => 1, "act" => "Box", "set" => [] })]
    phone.open_again
    phone.run

    assert_includes phone.ids, "odd"
  end

  def test_a_copy_that_comes_back_gets_what_was_entered_since
    mac.take_order("Ansel Birch")
    mac.folder.copy_to(File.join(@place, "Copy")).then { |work| nil while work.go_on }
    mac.take_order("Wren Vale")
    share
    mac.open_again { Bakery::Folder.bring_back(File.join(@place, "Copy"), File.join(@place, "Mac")).then { |work| nil while work.go_on } }
    share

    assert_alike
    assert_equal ["Ansel Birch", "Wren Vale"], mac.names
  end

  # The power can go in the middle of a note, and the next one then follows half of it.
  def test_a_note_that_was_cut_short_anywhere_is_as_if_it_was_never_made
    path = File.join(@place, "Cut")
    notes = { "owner" => "_ada", "x-1" => "cafebabe" }
    Bakery::Ledger.new(path).note(notes)
    file = File.join(path, "Sharing", "Notes")
    whole = File.read(file)
    whole.size.times do |length|
      File.write(file, whole[0, length])
      [Bakery::Ledger.new(path), Bakery::Ledger.new(path).tap { |one| one.note("x-2" => "deadbeef") } && Bakery::Ledger.new(path)].each do |ledger|
        notes.each { |name, word| assert_includes [nil, word], ledger[name], "after #{length} bytes" }
      end
    end
  end

  def test_a_disk_that_was_full_as_changes_arrived_gets_them_later
    share
    mac.take_order("Ansel Birch")
    mac.run
    journal = phone.folder.book.instance_variable_get(:@journal)
    journal.define_singleton_method(:add) { |*| raise Bakery::NotKept.new(:not_saved, "full") }
    phone.look
    journal.singleton_class.remove_method(:add)

    assert_equal [:disk, []], [phone.kind, phone.names]
    phone.look

    assert_equal [:shared, ["Ansel Birch"]], [phone.kind, phone.names]
  end

  # The program ends once in each round, a step later than in the one before, until there is
  # no step left to end at.
  def test_the_end_of_the_program_anywhere_loses_nothing_and_doubles_nothing
    (1..).each do |moment|
      setup
      @mac = @phone = nil
      mac.edit(mac.take_order("Ansel Birch")).add_photo("a picture")
      [mac, phone].each { |one| 4.times { |n| one.take_order("#{n} of #{one.equal?(mac)}") } }
      phone.sharing.go_ahead if phone.kind == :apart
      count = 0
      Writing.trouble = phone.cloud.trouble = -> { raise PowerCut if (count += 1) == moment }
      begin
        share
      rescue PowerCut
        Writing.trouble = phone.cloud.trouble = nil
        [phone, mac].each(&:open_again)
      end
      Writing.trouble = phone.cloud.trouble = nil
      [phone, mac].each { |one| one.run || (one.sharing.go_ahead if one.kind == :apart) }
      share

      assert_alike
      assert_equal 9, mac.records.orders.all.size, "after #{moment}"
      assert_equal @cloud.account("ada").log.uniq, @cloud.account("ada").log, "nothing went twice, after #{moment}"
      assert_equal Bakery::Outbox::MARK, @cloud.account("ada").log.first
      break assert_operator moment, :>, 20 if count < moment

      teardown
    end
  end
end
