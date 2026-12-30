# frozen_string_literal: true

# A bakery with several people in it, who each have an account: who did what there.
require "minitest/autorun"
require_relative "filled_in"
require_relative "looking"
require_relative "fake_history"
require_relative "held_to_signatures"
require_relative "on_record"
require_relative "bakery_parts"
require_relative "order_parts"
require_relative "../lib/main/core"

class PeopleTest < Minitest::Test
  HeldToSignatures.watch(Bakery::ViewModels)

  # A device of somebody's, with a bakery that is kept in memory. Without `by`, it is its owner's.
  class Device
    attr_reader :records, :history, :book

    def initialize(by = nil)
      @book = Bakery::Book.new(by:)
      @records = BakeryParts.empty(book, clock: -> { Time.new(2027, 3, 1, 9) })
      @history = FakeHistory.new
    end

    def house = Bakery::House.new(records, history:, presenters: Bakery::Presenters::Mac.new)
    def take_order(name, **) = OrderParts.take(records, history:).call(customer: Bakery::Customer.new(name:), **, allergy_free: true)
    def edit(id) = OrderParts::OneOrder.new(records, id, history:)
    # What it shares, as it leaves the device.
    def changes = book.changes.map { |change| Bakery::Change.from(JSON.parse(JSON.generate(change.to_json_hash))) }
  end

  def setup
    @owner = Device.new
    @wren = Device.new("_wren")
    BakeryParts.beginning(@owner.records).call
    share
  end

  # Everybody hears what the others are called.
  def introduce
    BakeryParts.name_people(@owner.records).call("_wren" => "Wren Vale")
    BakeryParts.name_people(@wren.records).call(Bakery::People::OWNER => "Ada Birch")
    share
  end

  def share = [[@owner, @wren], [@wren, @owner]].each { |from, to| to.records.receive(from.changes) }
  def taken_by(device, id) = Looking.at(device.house.order_page(id)).facts["Cake"]["Taken by"]
  def paid(device, id) = Looking.at(device.house.order_page(id)).bill.map(&:reason).grep(/\A(Paid|Given)/)

  def test_an_order_and_a_payment_say_who_took_them
    introduce
    id = @wren.take_order("Ansel Birch", received: 20_00)
    share
    @owner.edit(id).take_payment(5_00)
    @owner.edit(id).take_payment(-1_00)
    share

    assert_equal ["Wren Vale", "you"], [@owner, @wren].map { |one| taken_by(one, id) }
    assert_equal ["Paid to Wren Vale", "Paid to you", "Given back by you"], paid(@owner, id)
    assert_equal ["Paid to you", "Paid to Ada Birch", "Given back by Ada Birch"], paid(@wren, id)
  end

  # Whoever works alone sees what they always saw, and their file says nothing else.
  def test_an_owner_who_works_alone_sees_nothing_of_it
    id = @owner.take_order("Ansel Birch", received: 20_00)

    assert_nil taken_by(@owner, id)
    assert_equal ["Paid"], paid(@owner, id)
    refute_includes @owner.changes.last.to_json_hash, "by"
  end

  # The book has nothing yet that somebody could have done.
  def test_an_order_that_nobody_has_taken_yet_says_only_what_is_paid
    introduce
    draft = FilledIn.new(@wren.house.draft)
    draft.name = "Ansel Birch"
    draft.order.settle(20, false)
    page = draft.part(:page)

    assert_equal [["Paid", "-$20"], ""], [page.bill.map { |line| [line.reason, line.amount] }.at(-2), page.taken_by]
  end

  # What somebody did stays, whether or not anybody knows their name.
  def test_somebody_whose_name_nobody_knows_is_somebody
    introduce
    @owner.records.receive([Bakery::Change.new(id: "x-1", at: 1, act: "Payment", by: "_fern", writes: @wren.book.changes.first.writes)])
    stranger = Device.new("_fern")
    stranger.records.receive(@owner.changes)
    id = stranger.take_order("Lucian Marsh")
    @owner.records.receive(stranger.changes)

    assert_equal "somebody else", taken_by(@owner, id)
  end

  # Two people changed one order without knowing of each other.
  def test_each_sees_who_wrote_what_does_not_count
    introduce
    id = @owner.take_order("Ansel Birch")
    share
    @owner.edit(id).change(notes: "Call first")
    @wren.edit(id).change(notes: "Leave at the door")
    share

    warnings = [@owner, @wren].flat_map { |one| Looking.at(one.house.order_page(id)).warnings }
    lost = OnRecord.order(@owner.records, id).notes == "Call first" ? "“Leave at the door”" : "“Call first”"

    assert_equal 2, warnings.grep(/#{lost} as the notes/).size
    assert_equal(lost.include?("door") ? ["Wren Vale also wrote", "You also wrote"] : ["You also wrote", "Ada Birch also wrote"], warnings.map { |one| one[/\A.*wrote/] })
  end

  def test_an_undo_leaves_alone_what_somebody_else_did
    introduce
    id = @owner.take_order("Ansel Birch")
    share
    @owner.edit(id).change(notes: "Call first")
    share
    @wren.edit(id).change(notes: "Leave at the door")
    share
    @owner.history.undo
    @owner.history.undo

    assert_empty @wren.history.acts.reject { |act, _| act == "Change of Notes" }
    assert_equal "Leave at the door", @owner.book.facts[["order", id]]["notes"]
  end

  # Nobody has to be named before the others see that somebody else did it.
  def test_somebody_without_a_name_is_somebody_else_all_the_same
    id = @wren.take_order("Ansel Birch")
    share

    assert_equal ["somebody else", "you"], [@owner, @wren].map { |one| taken_by(one, id) }
  end

  # Facts come from a Checkpoint once there are years of changes, and not from the changes.
  def test_somebody_without_a_name_is_still_there_in_the_facts_of_a_checkpoint
    @wren.take_order("Ansel Birch")
    share
    pieces = @owner.book.facts.pieces(5).map { |piece| JSON.parse(JSON.generate(piece.call)).then { |some| -> { some } } }

    assert_equal ["_wren"], Bakery::Facts.from(pieces).people
  end

  def test_what_somebody_calls_themselves_counts_and_what_icloud_calls_them_only_until_then
    introduce
    before = @owner.changes.size
    names = BakeryParts.name_people(@owner.records)
    names.call("_wren" => "Wren Vale")
    names.call("_wren" => "")

    assert_equal before, @owner.changes.size
    names.call("_wren" => "W. V.")

    assert_equal "Wren Vale", @owner.records.staff.people["_wren"].name
    mine = BakeryParts.name_people(@wren.records)
    mine.call_me(" Wren Marsh ")
    mine.call_me(" ")
    share

    assert_equal ["Wren Marsh"] * 2, [mine.mine, @owner.records.staff.people["_wren"].name]
  end
end
