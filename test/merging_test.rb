# frozen_string_literal: true

# How the changes of two devices become one bakery, without a network.
require "minitest/autorun"
require_relative "pantry_parts"
require_relative "on_record"
require_relative "fake_history"
require_relative "worded"
require_relative "written_down"
require_relative "bakery_parts"
require_relative "order_parts"
require_relative "../lib/main/core"

class MergingTest < Minitest::Test
  include Worded

  ORDER = %w[order o1].freeze
  NOON = Time.new(2027, 3, 1, 12)

  def setup
    @times = { mac: NOON, phone: NOON }
    @mac = book(:mac)
    @phone = book(:phone)
    @mac.write("New Order", { ORDER => { "message" => "Bon Voyage", "tiers" => 1 } })
    share
  end

  def book(device) = Bakery::Book.new(clock: -> { @times[device] += 1 })
  def write(book, **fields) = book.write("Change", { ORDER => fields.transform_keys(&:to_s) })
  def says(book) = book.facts[ORDER]["message"]

  # The network is back.
  def share
    @phone.receive(@mac.changes.dup)
    @mac.receive(@phone.changes.dup)
  end

  def test_changes_to_different_parts_of_one_order_are_both_kept
    write(@mac, tiers: 3)
    write(@phone, message: "Farewell")
    share

    assert_equal [{ "message" => "Farewell", "tiers" => 3 }] * 2, [@mac, @phone].map { |book| book.facts[ORDER] }
  end

  def test_of_two_changes_to_one_part_the_later_counts_and_the_other_can_be_seen_on_both
    write(@mac, message: "Farewell")
    @times[:phone] += 60
    write(@phone, message: "So Long")
    share

    [@mac, @phone].each do |book|
      assert_equal "So Long", says(book)
      assert_equal ["Farewell"], book.facts.others(ORDER, "message")
    end
  end

  # Whoever settles it reads what the other wrote, and never what the book has of it.
  def test_the_other_version_of_any_part_of_an_order_is_told_in_words
    records = Bakery::Sample.records
    order = records.orders.all.first
    fields = OnRecord.fields(records, "order", order.id).merge(OnRecord.fields(records, "customer", order.customer.id))
    says = ->(field, value) { value && Bakery::Reading::SAYS.key?(field) ? Bakery::Reading::SAYS.fetch(field).call(value) : value }
    told = fields.except("here", "sample", "number").map { |field, value| cautions([Bakery::OtherVersion.of(nil, field, says.call(field, value))]).first }

    assert_empty told.grep(/this version|[\[{\]}]|nil|T\d\d:/)
    assert_equal "Somebody also wrote “#{Bakery::Words.pickup(order.pickup)}” as the pickup, on another device. Enter it again as it should be.", told.grep(/pickup/).first
    assert_equal "Somebody also chose another icing, on another device. Enter it again as it should be.", told.grep(/icing/).first
    assert_equal "Somebody also left the photo empty, on another device. Enter it again as it should be.", cautions([Bakery::OtherVersion.of(nil, "photo", nil)]).first
  end

  def test_an_order_says_so_when_two_later_versions_differ_in_what_this_one_does_not_know
    all_records = [@mac, @phone].map { |book| BakeryParts.empty(book) }
    BakeryParts.beginning(all_records.first).call
    id = OrderParts.take(all_records.first, history: FakeHistory.new).call(customer: Bakery::Customer.new(name: "Ansel Birch"), pickup: NOON + 86_400, allergy_free: true)
    all_records.last.receive(@mac.changes)
    [@mac, @phone].zip([[["Farewell", {}]], [["Fare", { "size" => 2 }], ["well", {}]]]).each { |book, look| book.write("Change", { ["order", id] => { "sprinkles" => look, "candles" => look } }) }
    all_records.last.receive(@mac.changes)
    warnings = cautions(OrderParts.cautions(all_records.last).of(OnRecord.order(all_records.last, id)))

    assert_equal ["Somebody also changed something on another device that this version of the app can’t show. Look at the order in the latest version."], warnings.grep(/another device/)
  end

  def test_writing_the_part_again_settles_it_everywhere
    test_of_two_changes_to_one_part_the_later_counts_and_the_other_can_be_seen_on_both
    write(@mac, message: "So Long")
    share

    assert_empty @phone.facts.others(ORDER, "message")
  end

  def test_a_clock_that_was_a_year_ahead_wins_nothing_afterwards
    @times[:phone] += 365 * 86_400
    write(@phone, message: "So Long")
    @times[:phone] = NOON + 60
    share
    write(@mac, message: "Farewell")
    share

    assert_equal ["Farewell"] * 2, [says(@mac), says(@phone)]
    assert_empty @phone.facts.others(ORDER, "message")
  end

  def test_the_order_in_which_changes_arrive_makes_no_difference
    write(@mac, message: "Farewell")
    write(@phone, message: "So Long")
    write(@phone, message: "So Long, Bea", tiers: 2)
    share
    write(@mac, message: "Adieu")

    @mac.changes.permutation do |changes|
      facts = Bakery::Facts.new
      changes.each { |change| facts.take(change) }

      assert_equal({ "message" => "Adieu", "tiers" => 2 }, facts[ORDER])
      assert_empty facts.others(ORDER, "message")
    end
  end

  def test_a_change_that_arrives_twice_counts_once
    write(@phone, tiers: 2)
    @mac.receive(@phone.changes * 2)
    @mac.receive(@phone.changes.dup)

    assert_equal 2, @mac.changes.size
  end

  def test_undo_leaves_what_somebody_else_wrote_since
    undo = write(@mac, message: "Farewell", tiers: 3)
    share
    write(@phone, message: "So Long")
    share
    @mac.put_back("Change", undo)

    assert_equal({ "message" => "So Long", "tiers" => 1 }, @mac.facts[ORDER])
  end

  def test_undo_leaves_what_two_devices_do_not_agree_on
    undo = write(@mac, message: "Farewell")
    write(@phone, message: "So Long")
    share

    assert_nil @mac.put_back("Change", undo)
    assert_equal ["Farewell", "So Long"], [says(@mac), *@mac.facts.others(ORDER, "message")].sort
  end

  # A device with a later version of the app knows more.
  def test_what_a_later_version_added_is_passed_on_and_kept
    later = Bakery::Change.from({ "id" => "new-1", "at" => 1, "act" => "Box", "set" => [["box", "b1", { "size" => [12] }], ["order", "o1", { "ribbon" => ["red"] }]], "by" => "Wren" })
    @mac.receive([later])
    write(@mac, tiers: 2)
    share

    assert_equal({ "size" => 12 }, @phone.facts[%w[box b1]])
    assert_equal "red", @phone.facts[ORDER]["ribbon"]
    assert_equal later.to_json_hash, @phone.changes.find { |change| change.id == "new-1" }.to_json_hash
  end
end

# What the staff see once two devices share what they did apart.
class SharedShopTest < Minitest::Test
  include Worded

  include WrittenDown

  NINE = Time.new(2027, 3, 1, 9)

  def setup
    @mac, @phone = Array.new(2) { Bakery::Book.new(clock: -> { NINE }) }
    BakeryParts.beginning(records(@mac)).call
    @number = OrderParts.take(records(@mac), history: FakeHistory.new).call(customer: Bakery::Customer.new(name: "Ansel Birch"), allergy_free: true)
    share
  end

  # They are read from the book as they are made, so these have what was shared.
  def records(book) = BakeryParts.empty(book, clock: -> { NINE })
  def edit(book) = OrderParts::OneOrder.new(records(book), @number, history: FakeHistory.new)
  def pantry(book) = PantryParts.stock(records(book), history: FakeHistory.new)

  def share
    @phone.receive(@mac.changes.dup)
    @mac.receive(@phone.changes.dup)
  end

  def test_a_shop_that_is_open_shows_what_arrives
    open = records(@phone)
    heard = []
    open.bell.watch { |what| heard << what }
    2.times { OrderParts.take(records(@mac), history: FakeHistory.new).call(allergy_free: true) }
    edit(@mac).change(notes: "Call first")
    OrderParts.take(open, history: FakeHistory.new).call(allergy_free: true)
    open.receive(@mac.changes.to_a)

    assert_equal %i[orders orders], heard
    assert_equal records(@phone).orders.all.sort_by(&:id), open.orders.all.sort_by(&:id)
    assert_equal "Call first", OnRecord.order(open, @number).notes
  end

  # Things can come before what they need, such as an order before its flavor.
  def test_a_shop_that_is_open_takes_changes_in_whatever_order_they_come
    history = FakeHistory.new
    mac = records(@mac)
    matcha = write_ingredient(mac, history, name: "Matcha", unit: "lb")
    write_flavor(mac, history, name: "Matcha", contains: ["Milk"], takes: { matcha => 0.5, "flour" => 1 })
    order = edit(@mac)
    order.change_cake(flavors: %w[Matcha Lemon])
    order.change_customer(phone: "555-0177")
    order.take_payment(20_00)
    order.advance
    pantry(@mac).restock("Matcha", 3)
    20.times do |seed|
      open = records(book = Bakery::Book.new)
      @mac.changes.shuffle(random: Random.new(seed)).each { |change| open.receive([change]) }

      assert_equal records(@mac).orders.all, open.orders.all
      assert_equal records(@mac).shelves.pantry.on_shelf(matcha), open.shelves.pantry.on_shelf(matcha)
      assert_equal records(@mac).customers.all, open.customers.all
      assert_equal @mac.facts.all("order"), book.facts.all("order")
    end
  end

  # The same of both devices, once they have shared.
  def on_both
    share
    @mac.facts.all("order").each_key { |id| assert_equal OnRecord.order(records(@mac), id), OnRecord.order(records(@phone), id) }
    yield records(@phone)
  end

  # Each device writes what a bakery begins with, and the second can do so long after an
  # owner changed it on the first.
  def test_what_a_bakery_begins_with_never_takes_the_place_of_what_somebody_entered
    later = Bakery::Book.new(clock: -> { NINE + 86_400 })
    write_flavor(records(@mac), FakeHistory.new, "vanilla", name: "Madagascar")
    BakeryParts.beginning(records(later)).call
    changes = [*@mac.changes, *later.changes]

    [changes, changes.reverse].each do |arriving|
      book = Bakery::Book.new.tap { |one| one.receive(arriving) }

      assert_equal "Madagascar", book.facts[%w[flavor vanilla]]["name"]
      assert_empty book.facts.others(%w[flavor vanilla], "name")
    end
  end

  def test_two_orders_that_are_taken_at_once_are_two_with_names_of_their_own
    [@mac, @phone].each { |book| OrderParts.take(records(book), history: FakeHistory.new).call(allergy_free: true) }

    on_both { |records| assert_equal %w[1 2 2B], records.orders.all.map(&:label).sort }
  end

  def test_a_cake_that_two_people_put_into_the_oven_has_taken_its_flour_once
    [@mac, @phone].each { |book| edit(book).advance }

    on_both do |records|
      assert_equal [1, -1.0], [OnRecord.oven(records).batches.size, records.shelves.pantry.on_shelf("Flour")]
      assert_empty warnings_of(OrderParts::OneOrder.new(records, @number, history: FakeHistory.new))
    end
  end

  def test_two_payments_and_two_deliveries_both_count
    [@mac, @phone].each do |book|
      edit(book).take_payment(20_00)
      pantry(book).restock("Flour", 5)
    end

    on_both { |records| assert_equal [40_00, 10], [OnRecord.order(records, @number).received, records.shelves.pantry.on_shelf("Flour")] }
  end

  def test_two_counts_of_one_shelf_do_not_add_up
    [@mac, @phone].each { |book| pantry(book).count("Flour", 12) }

    on_both { |records| assert_equal 12, records.shelves.pantry.on_shelf("Flour") }
  end

  def test_whoever_opens_the_order_hears_of_the_message_that_does_not_count
    edit(@mac).change_cake(message: "Bon Voyage")
    edit(@phone).change_cake(message: "Farewell")

    on_both do |records|
      other = (["Bon Voyage", "Farewell"] - [OnRecord.order(records, @number).cake.message]).first

      assert_includes warnings_of(OrderParts::OneOrder.new(records, @number, history: FakeHistory.new)).join, "“#{other}” as the message"
    end
  end

  def test_whoever_opens_the_order_hears_that_the_cake_was_baked_before_it_changed
    edit(@mac).advance
    edit(@phone).change_cake(tiers: 2)

    on_both { |records| assert_includes warnings_of(OrderParts::OneOrder.new(records, @number, history: FakeHistory.new)), "The cake was baked before the order changed. Bake it anew, or put the order back." }
  end

  def test_whoever_puts_such_an_order_back_keeps_the_cake_that_was_baked
    edit(@mac).advance
    edit(@phone).change_cake(tiers: 2)
    on_both do |records|
      order = OrderParts::OneOrder.new(records, @number, history: FakeHistory.new)
      order.change_cake(tiers: 1)

      assert_equal [Bakery::Stage::BAKING, []], [order.order.stage, order.warnings]
    end
  end
end
