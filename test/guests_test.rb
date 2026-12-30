# frozen_string_literal: true

# A bakery with several people in it, each with devices of their own, through an iCloud that needs
# no network.
require "minitest/autorun"
require "tmpdir"
require_relative "forgotten"
require_relative "worded"
require_relative "support/known_bugs"
require_relative "sharing_device"
require_relative "on_record"

class GuestsTest < Minitest::Test
  include Worded

  def setup
    @place = Dir.mktmpdir
    @cloud = FakeCloud.new
    @devices = []
    ada.take_order("Ansel Birch")
    ada.run
    @cloud.let_in("ada", "wren", :change)
  end

  def teardown
    @devices.each { |device| device.folder.close }
    FileUtils.remove_entry(@place)
  end

  def device(name, **) = SharingDevice.new(@cloud, File.join(@place, name), **).tap { |one| @devices << one }
  def ada = @ada ||= device("Ada").begin
  def wren = @wren ||= device("Wren", guest: "wren").begin
  def share = 3.times { [ada, wren].each(&:look) }
  # People with the names that iCloud has for them.
  def called(names) = names.transform_values { |name| Bakery::Sharing::Member.new(name, true) }
  def lost(device) = device.sharing.lost.map(&:act)
  def journal(device) = File.read(File.join(device.folder.path, Bakery::Journal::NAME))

  def test_a_guest_has_the_bakery_and_what_each_does_is_with_both
    wren.take_order("Lucian Marsh")
    share

    assert_equal ["Ansel Birch", "Lucian Marsh"], ada.names
    assert_equal ada.names, wren.names
    assert_equal %i[shared shared], [ada.kind, wren.kind]
    assert_equal ["wren", nil], ["Lucian Marsh", "Ansel Birch"].map { |name| ada.records.orders.all.find { |one| one.customer.name == name } }.map { |order| ada.folder.book.facts.by(["order", order.id], "here") }
    assert_equal %w[ada], @cloud.accounts.keys
  end

  def test_what_an_owner_and_a_guest_change_apart_is_merged
    share
    id = wren.records.orders.all.first.id
    [ada, wren].each { |one| one.cloud.online = false }
    ada.edit(id).change_cake(tiers: 2)
    wren.edit(id).change(notes: "Call first")
    [ada, wren].each { |one| one.cloud.online = true }
    share

    [ada, wren].each { |one| assert_equal [2, "Call first"], OnRecord.order(one.records, id).then { |order| [order.cake.tiers, order.notes] } }
  end

  # They heard of it only now, so what they did meanwhile isn't in the bakery, on any device.
  def test_a_guest_who_may_only_look_from_now_on_hears_what_got_lost
    share
    wren.cloud.online = false
    wren.take_order("Lucian Marsh")
    @cloud.let_in("ada", "wren", :look)
    wren.cloud.online = true
    share

    assert_equal [:watching, ["New Order"]], [wren.kind, lost(wren)]
    assert_empty lost(wren)
    [ada, wren].each { |one| assert_equal ["Ansel Birch"], one.names }
    refute_includes journal(wren), "Lucian"
    refute_includes @cloud.words, "Lucian"
  end

  def test_a_guest_who_may_only_look_changes_nothing_and_sees_everything
    @cloud.let_in("ada", "wren", :look)
    share
    told = []
    wren.records.when_not_kept { |error| told << reason_of(error) }
    before = wren.ids
    id = wren.records.orders.all.first.id
    wren.edit(id).change(notes: "Call first")
    wren.edit(id).take_payment(5_00)

    assert_equal ["You can look at this bakery, and not change it."] * 2, told
    assert_equal [before, []], [wren.ids, wren.history.acts]
    refute BakeryParts.forget(wren.records, BakeryParts::Forgets.new(wren.folder)).call(OnRecord.order(wren.records, id).customer.id)
    ada.take_order("Lucian Marsh")
    ada.run
    wren.open_again
    share

    assert_equal ["Ansel Birch", "Lucian Marsh"], wren.names
    refute_predicate wren.records.staff, :may_change?
  end

  # The owner forgets somebody on a device with a later version of the app, which also writes something
  # that this one can't read in the change that forgets them.
  def forget_by_a_later_version(order)
    Forgotten.call(ada.records, ada.folder, order.customer.id)
    3.times { ada.look }
    account = @cloud.account("ada")
    id = account.log.reverse.find { |one| account.records[one]&.last.to_s.include?("\"act\":\"Forget Customer\"") }
    change = JSON.parse(account.records[id].last)
    change["set"].find { |kind, *| kind == "order" }.last["pickup"] = ["2027-W09-1T12:00", wren.folder.book.facts.over(["order", order.id], "pickup")]
    account.records[id] = [:change, JSON.generate(change)]
  end

  bug "A guest who may only look takes back that they forgot somebody, when the change that says so stays out, and forgets them again at each start",
      :test_a_guest_who_may_only_look_forgets_once_and_for_all_somebody_whom_a_change_that_stays_out_forgets
  def test_a_guest_who_may_only_look_forgets_once_and_for_all_somebody_whom_a_change_that_stays_out_forgets
    share
    @cloud.let_in("ada", "wren", :look)
    share
    forget_by_a_later_version(wren.records.orders.all.first)
    gone = -> { [wren.names, wren.records.customers.all.map(&:name)] }
    wren.look

    assert_equal [:strange, [["Forgotten Customer"], []]], [wren.kind, gone.call]
    refute_includes journal(wren), "Ansel"
    wren.open_again

    assert_equal [["Forgotten Customer"], []], gone.call
  end

  def test_a_guest_who_may_change_it_again_can
    @cloud.let_in("ada", "wren", :look)
    share
    @cloud.let_in("ada", "wren", :change)
    share
    wren.take_order("Lucian Marsh")
    share

    assert_equal ["Ansel Birch", "Lucian Marsh"], ada.names
  end

  def test_whoever_is_taken_out_hears_it_and_what_they_did_stays
    wren.take_order("Lucian Marsh")
    share
    wren.cloud.online = false
    wren.take_order("Too Late")
    @cloud.let_in("ada", "wren", nil)
    wren.cloud.online = true
    [-> { wren.look }, -> { wren.open_again && wren.run }].each do |act|
      act.call

      assert_equal :ended, wren.kind
    end
    ada.look

    assert_equal ["Ansel Birch", "Lucian Marsh"], ada.names
    refute_includes @cloud.words, "Too Late"
  end

  def test_somebody_who_was_taken_out_hears_what_got_lost
    share
    wren.cloud.online = false
    wren.take_order("Too Late")
    @cloud.let_in("ada", "wren", nil)
    wren.cloud.online = true
    wren.look

    assert_equal ["New Order"], lost(wren)
  end

  # A network that is away, and an account that is signed out, are no reason to end anything.
  def test_nothing_ends_before_icloud_says_so
    share
    wren.cloud.online = false
    wren.look

    assert_equal :unreachable, wren.kind
    wren.cloud.online = true
    wren.cloud.owner = nil
    wren.open_again
    wren.run

    assert_equal [:signed_out, ["Ansel Birch"]], [wren.kind, wren.names]
  end

  def test_a_bakery_that_its_owner_deleted_ends_for_the_others_and_never_goes_back
    share
    @cloud.delete("ada")
    share

    assert_equal %i[removed ended], [ada.kind, wren.kind]
    assert_empty @cloud.accounts
  end

  def test_nobody_else_is_in_a_bakery_that_was_deleted_nor_once_its_owner_shares_it_anew
    share
    members = -> { ada.sharing.standing.members.keys }

    assert_equal %w[owner wren], members.call
    @cloud.delete("ada")
    ada.look

    assert_equal [:removed, []], [ada.kind, members.call]
    ada.sharing.go_ahead
    ada.run

    assert_equal [:shared, []], [ada.kind, members.call]
  end

  # A window can still have the sharing of a bakery whose files are gone.
  def test_a_sharing_that_was_stopped_asks_and_reads_nothing_more
    share
    @cloud.let_in("ada", "wren", nil)
    wren.sharing.stop
    File.delete(File.join(wren.folder.path, Bakery::Journal::NAME))
    told = []
    wren.sharing.look_again(at_once: true) { told << :done }
    wren.run

    assert_equal [:done], told
  end

  # iCloud can take a while to show somebody the bakery that they have just been let into.
  def test_a_guest_waits_for_a_bakery_that_icloud_does_not_show_yet
    @cloud.let_in("ada", "wren", nil)
    early = device("Wren", guest: "wren")
    early.run

    assert_equal [:looking, true, []], [early.kind, early.sharing.standing.to_come, early.records.changes.to_a]
    early.cloud.online = false
    early.look

    assert early.sharing.standing.to_come, "it still comes once there is a network"
    early.cloud.online = true
    @cloud.let_in("ada", "wren", :change)
    early.look

    assert_equal [:shared, false, ["Ansel Birch"], 5], [early.kind, early.sharing.standing.to_come, early.names, early.records.flavors.all.size]
  end

  def test_a_customer_whom_the_owner_forgets_is_forgotten_by_the_guest_too
    id = ada.records.orders.all.first.id
    share
    @cloud.let_in("ada", "wren", :look)
    share
    Forgotten.call(ada.records, ada.folder, OnRecord.order(ada.records, id).customer.id)
    share

    refute_includes journal(wren), "Ansel"
    assert_equal ["Forgotten Customer"], wren.names
  end

  # An owner hears of whoever comes or goes, though nothing in the bakery changed.
  def test_each_device_knows_who_is_in_the_bakery_now
    share

    assert_equal [%w[owner wren]] * 2, [ada, wren].map { |one| one.sharing.standing.members.keys }
    heard = ada.heard.size
    @cloud.let_in("ada", "wren", :look)
    ada.look

    assert_equal [false, true], [ada.sharing.standing.members["wren"].may_change, ada.heard.size > heard]
    @cloud.let_in("ada", "wren", nil)
    ada.look

    assert_empty ada.sharing.standing.members
  end

  # Whoever opens the app in a cellar sees that they don't work alone.
  def test_each_device_knows_who_is_in_the_bakery_as_it_starts_without_a_network
    share
    @cloud.let_in("ada", "wren", :look)
    ada.look
    ada.cloud.online = false
    ada.open_again
    ada.run

    assert_equal [:unreachable, { "owner" => true, "wren" => false }], [ada.kind, ada.sharing.standing.members.transform_values(&:may_change)]
    @cloud.let_in("ada", "wren", nil)
    ada.cloud.online = true
    ada.look
    ada.cloud.online = false
    ada.open_again

    assert_empty ada.sharing.standing.members
  end

  def test_everybody_hears_what_the_others_are_called
    share
    ada.sharing.shared_with(called("wren" => "Wren Vale"))
    wren.sharing.shared_with(called("owner" => "Ada Birch"))
    share

    assert_equal ["Wren Vale", "Ada Birch"], [ada.records.staff.people["wren"].name, wren.records.staff.people[nil].name]
    @cloud.let_in("ada", "wren", :look)
    share
    before = wren.ids
    wren.sharing.shared_with(called("wren" => "Another"))

    assert_equal before, wren.ids
  end
end
