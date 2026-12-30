# frozen_string_literal: true

# What the bakery knows, which needs neither a window nor a phone.
require "minitest/autorun"
require_relative "pantry_parts"
require_relative "fake_history"
require_relative "worded"
require_relative "written_down"
require_relative "on_record"
require_relative "bakery_parts"
require_relative "order_parts"
require_relative "../lib/main/core"

class CakeTest < Minitest::Test
  Cake = Bakery::Cake

  def test_a_package_takes_an_s_for_several_unless_somebody_says_the_word
    assert_equal %w[sacks boxes], [Bakery::Package.of("sack", "", 20).several, Bakery::Package.of("box", "boxes", 6).several]
  end

  def test_a_cake_refuses_what_nobody_bakes
    assert_raises(ArgumentError) { Cake.new(tiers: 0) }
    assert_raises(ArgumentError) { Cake.new(tiers: 13) }
    assert_raises(ArgumentError) { Cake.new(shape: " ") }
    assert_raises(ArgumentError) { Cake.new(piping: -1) }
    assert_raises(ArgumentError) { Cake.of }
    assert_raises(KeyError) { Cake.of("Gravel") }
  end

  def test_tiers_take_turns_with_the_flavors
    cake = Cake.of("Vanilla", "Chocolate", tiers: 3)

    assert_equal %w[Vanilla Chocolate Vanilla], cake.tier_flavors.map(&:name)
    assert_in_delta 2.75, cake.takes["flour"]
    assert_in_delta 0.25, cake.takes["cocoa"]
  end

  def test_letters_are_light_on_dark_icing
    assert Bakery::Sample::COCOA.dark?
    refute Bakery::Sample::PINK.dark?
    assert_equal "#fff5e0", Bakery::Sample::CREAM.to_s
  end
end

class BillTest < Minitest::Test
  def bill(cake: {}, **parts)
    Bakery::Order.new(number: 1, customer: Bakery::Customer.new(name: "Ansel Birch"), pickup: Time.now, cake: Bakery::Cake.of(*cake.fetch(:flavors, ["Vanilla"]), **cake.except(:flavors)), **parts).bill
  end

  def test_the_total_is_the_sum_of_the_charges
    bill = bill(cake: { tiers: 2, flavors: %w[Vanilla Lemon], piping: 1 }, rush: true, discount: 5_00)

    assert_equal({ "6-inch tier" => 60_00, "9-inch tier" => 90_00, "More flavors" => 10_00, "Piping" => 16_00, "Rush" => 44_00, "Discount" => -5_00 },
                 bill.charges.to_h { |charge| [charge.reason, charge.cents] })
    assert_equal 215_00, bill.total
  end

  def test_a_line_for_nothing_is_left_out
    assert_equal ["6-inch tier"], bill(cake: { piping: 0 }).charges.map(&:reason)
  end

  def test_nobody_is_paid_to_take_a_cake
    assert_equal 0, bill(discount: 1000_00).total
  end
end

class ShopTest < Minitest::Test
  include Worded

  include WrittenDown

  DATE = Date.new(2027, 3, 1)
  Stage = Bakery::Stage

  def setup
    @clock = FakeClock.new(Time.new(2027, 3, 1, 9))
    @history = FakeHistory.new
  end

  def records = @records ||= Bakery::Sample.records(DATE, clock: @clock)
  def edit(customer) = OrderParts::OneOrder.new(records, records.orders.all.find { |order| order.customer.name == customer }.number, history: @history)
  def tobias = edit("Tobias Marsh")
  def oven = OrderParts.oven(records, history: @history)
  def pantry = PantryParts.stock(records, history: @history)
  def set_up = BakeryParts.set_up(records, history: @history)

  def wait(minutes)
    @clock.pass(minutes)
    oven.look
  end

  def test_another_tier_raises_the_price_and_takes_flour
    price = tobias.order.price
    flour = records.shelves.pantry.left("Flour")
    tobias.change_cake(tiers: 2)

    assert_operator tobias.order.price, :>, price
    assert_in_delta flour - 0.75, records.shelves.pantry.left("Flour")
  end

  def test_an_order_that_is_canceled_before_it_is_baked_gives_back_what_it_took
    left = records.shelves.pantry.left("Flour")
    order = tobias
    order.cancel

    assert_operator records.shelves.pantry.left("Flour"), :>, left
    refute_predicate order, :stands?
    assert_equal [true, 0], [order.order.canceled, order.order.owed]
  end

  def test_an_order_that_is_canceled_once_it_is_baked_has_used_its_flour_and_is_owed
    order = tobias
    order.advance
    left = records.shelves.pantry.left("Flour")
    order.cancel

    assert_equal left, records.shelves.pantry.left("Flour")
    assert_operator order.order.owed, :>, 0
    assert_equal [order.id], OrderParts.find(records, part: "Canceled").orders.map(&:id)
  end

  def test_a_customer_who_paid_and_cancels_has_money_to_get_back
    order = edit("Odalys Finch")
    paid = order.order.received
    order.cancel

    assert_equal(-paid, order.order.owed)
    assert_includes OrderParts.find(records, part: "Unpaid").orders.map(&:id), order.id
    order.take_payment

    assert_equal 0, order.order.received
  end

  def test_an_order_that_grows_after_it_is_paid_owes_the_difference
    order = edit("Odalys Finch")

    assert order.order.paid
    order.change_cake(piping: 5)

    assert_equal [false, 24_00], [order.order.paid, order.order.owed]
    order.change(paid: true)

    assert_equal 0, order.order.owed
  end

  def test_a_cake_with_other_tiers_is_baked_anew_and_what_the_first_took_is_gone
    order = tobias
    before = records.shelves.pantry.on_shelf("Flour")
    order.advance
    order.change_cake(message: "Sorry")

    assert_equal Stage::BAKING, order.order.stage
    order.change_cake(tiers: 2)

    assert_equal [Stage::ORDERED, []], [order.order.stage, OnRecord.oven(records).batches]
    order.advance

    assert_in_delta before - 0.75 - 1.5, records.shelves.pantry.on_shelf("Flour")
  end

  ANEW = "The cake has to be baked anew, since the order changed after the first one went into the oven. The ingredients of the first cake are used up."

  def test_an_order_says_that_its_cake_has_to_be_baked_anew_until_it_is_baked_or_the_change_undone
    [{ tiers: 2 }, { sizes: Bakery::Size.read("9") }, { flavors: ["Lemon"] }, { shape: "Square" }].product([1, 2, 3]) do |parts, steps|
      @records = nil
      order = tobias
      steps.times { order.advance }
      first = order.order
      order.change_cake(message: "Sorry", icing: Bakery::Color.new(0.1, 0.2, 0.3), piping: 4)

      assert_equal [first.stage, false], [order.order.stage, warnings_of(order).include?(ANEW)], parts.to_s
      order.change_cake(**parts)

      assert_equal [Stage::ORDERED, true], [order.order.stage, warnings_of(order).include?(ANEW)], parts.to_s
      OrderParts::OneOrder.new(records, order.id, history: FakeHistory.new).change(notes: "Call first")

      assert_includes warnings_of(order), ANEW
      @history.undo

      assert_equal [first.stage, first.used, false], [order.order.stage, order.order.used, warnings_of(order).include?(ANEW)], parts.to_s
      order.change_cake(**parts)
      order.advance

      refute_includes warnings_of(order), ANEW
    end
  end

  def test_whoever_edits_an_order_reads_that_its_cake_has_to_be_baked_anew_before_they_are_done
    order = tobias
    order.advance
    draft = OrderParts.draft(records, history: @history, number: order.id)
    draft.change_cake(message: "Sorry")

    assert_nil cautions([*draft.anew]).first
    draft.change_cake(tiers: 2)

    assert_equal [ANEW, true], [cautions([*draft.anew]).first, warnings_of(draft).include?(ANEW)]
    assert_empty warnings_of(draft).grep(/put the order back/)
    draft.change_cake(tiers: 1)

    assert_nil cautions([*draft.anew]).first
    draft.change_cake(tiers: 2)
    draft.write_down

    assert_equal [Stage::ORDERED, true], [order.order.stage, warnings_of(order).include?(ANEW)]
    @history.undo

    assert_equal [Stage::BAKING, 1], [order.order.stage, order.order.cake.tiers]
  end

  def test_whoever_edits_an_order_reads_so_too_when_its_cake_went_into_the_oven_meanwhile
    order = tobias
    draft = OrderParts.draft(records, history: @history, number: order.id)
    draft.change_cake(tiers: 2)

    assert_nil cautions([*draft.anew]).first
    order.advance

    assert_equal ANEW, cautions([*draft.anew]).first
  end

  def test_prices_change_for_the_orders_to_come
    price = tobias.order.price
    set_up.set_number(:first_tier, 99_99)

    assert_equal price, tobias.order.price
    number = OrderParts.take(records, history: @history).call(allergy_free: true)

    assert_equal 107_99, OnRecord.order(records, number).price
  end

  def test_a_name_is_put_right_in_one_place_and_an_order_keeps_the_one_it_was_sold_with
    write_flavor(records, @history, "chocolate", name: "Dark Chocolate")
    write_ingredient(records, @history, "cocoa", name: "Dutch Cocoa")

    assert_equal ["Chocolate"], tobias.order.cake.flavors
    assert_equal "Dark Chocolate", OnRecord.flavor(records, "Dark Chocolate").name
    tobias.advance

    assert_in_delta 2.75, records.shelves.pantry.on_shelf("Dutch Cocoa")
  end

  def test_what_spilled_and_what_somebody_counted
    pantry.lose("Eggs", 12)

    assert_equal 190 - 12 - 11, records.shelves.pantry.on_shelf("Eggs")
    pantry.count("Eggs", 150)

    assert_equal 150, records.shelves.pantry.on_shelf("Eggs")
    pantry.restock("Eggs", 30)

    assert_equal 180, records.shelves.pantry.on_shelf("Eggs")
  end

  # Clocks go forward at 2 a.m. on March 14, 2027, in this zone, and back on November 7.
  def in_new_york
    zone = ENV.fetch("TZ", nil)
    ENV["TZ"] = "America/New_York"
    yield
  ensure
    ENV["TZ"] = zone
  end

  def test_a_pickup_at_noon_is_at_noon_across_the_change_to_summer_time
    in_new_york do
      order = tobias
      [Time.new(2027, 3, 13, 12), Time.new(2027, 3, 14, 12), Time.new(2027, 11, 7, 12)].each do |noon|
        order.change(pickup: noon)

        assert_equal [noon, noon.to_date], [order.order.pickup, order.order.date]
      end
    end
  end

  def test_a_cake_bakes_for_as_long_in_the_night_that_the_clocks_change
    in_new_york do
      @clock = FakeClock.new(Time.new(2027, 3, 14, 1, 30))
      tobias.advance
      wait(40)

      assert_equal [Time.new(2027, 3, 14, 3, 10), 29], [records.clock.now, OnRecord.oven(records).batches.first.left]
    end
  end

  def test_the_work_for_an_early_pickup_begins_the_evening_before
    tobias.change(pickup: Time.new(2027, 3, 11, 2))

    assert_equal([["Bake", 21]], OnRecord.diary(records).day(Date.new(2027, 3, 10)).tasks.map { |task| [task.kind, task.at.hour] })
    assert_equal ["Decorate", "Hand over"], OnRecord.diary(records).day(Date.new(2027, 3, 11)).tasks.map(&:kind)
  end

  def test_the_work_begins_as_long_before_a_pickup_as_the_bakery_says
    { bake: 30, decorate: 20 }.each { |name, hours| set_up.set_number(name, hours) }
    tobias.change(pickup: Time.new(2027, 3, 11, 12))

    assert_equal([["Bake", 6]], OnRecord.diary(records).day(Date.new(2027, 3, 10)).tasks.first(1).map { |task| [task.kind, task.at.hour] })
    assert_equal ["Hand over"], OnRecord.diary(records).day(Date.new(2027, 3, 11)).tasks.map(&:kind)
    set_up.set_number(:bake, 60)

    assert_equal ["Bake"], OnRecord.diary(records).day(Date.new(2027, 3, 9)).tasks.map(&:kind)
  end

  def test_the_orders_stay_in_their_order_and_on_their_days_whatever_changes
    same = lambda do
      found = BakeryParts.empty(OnRecord.book(records), clock: @clock)
      [found, records].map { |one| [one.orders.all.map(&:id), OnRecord.diary(one).days.to_h { |day| [day.date, day.orders.map(&:id)] }.sort] }.then { |anew, now| assert_equal(anew, now) }
    end
    OnRecord.diary(records).days
    random = Random.new(7)
    60.times do |turn|
      order = records.orders.all.sample(random:)
      edit = OrderParts::OneOrder.new(records, order.id, history: @history)
      case random.rand(5)
      when 0 then edit.change(pickup: Time.new(2027, 3, 1 + random.rand(6), 8 + random.rand(9), turn))
      when 1 then edit.cancel
      when 2 then edit.change(notes: turn.to_s)
      when 3 then OrderParts.take(records, history: @history).call(pickup: Time.new(2027, 3, 1 + random.rand(6), 7, turn), allergy_free: true)
      else @history.undo if @history.acts.any?
      end
      same.call
    end
  end

  # Two devices gave out one number, so a change to one order can change what the other is called.
  def test_the_order_that_changed_last_is_the_one_that_somebody_changed
    first, second = Array.new(2) { OrderParts.take(records, history: @history).call(allergy_free: true) }.sort
    records.write("Two Devices", { ["order", second] => { "number" => OnRecord.order(records, first).number } })
    OrderParts::OneOrder.new(records, second, history: @history).change(notes: "Call first")

    assert_equal second, records.orders.changed_last
    [second, first].each { |id| records.write("Undo", { ["order", id] => { "here" => false } }) }

    assert_nil records.orders.changed_last
  end

  def test_midnight_is_another_day_for_whoever_watches
    heard = []
    records.bell.watch { |what| heard << what }
    wait(1)

    assert_equal [:oven], heard
    wait(24 * 60)

    assert_equal %i[oven orders oven], heard
    assert_equal DATE + 1, records.clock.today
  end

  def test_a_delivery_and_a_count_are_as_somebody_reads_them_off
    bag = records.shelves.pantry["Flour"].packages.first
    dozen = records.shelves.pantry["Eggs"].packages.first
    before = records.shelves.pantry.on_shelf("Flour")

    assert_equal ["1 bag", "2 bags", "15 dozen"], [bag.count(1), bag.count(2), dozen.count(15)]
    assert_equal before + 100, pantry.after("Flour", 2, bag)
    pantry.restock("Flour", 2, bag)

    assert_equal before + 100, records.shelves.pantry.on_shelf("Flour")
    pantry.count("Eggs", 5, dozen => 15)

    assert_equal 185, records.shelves.pantry.on_shelf("Eggs")
  end

  def test_two_customers_can_have_one_name
    number = OrderParts.take(records, history: @history).call(customer: Bakery::Customer.new(name: "Imogen Vale", phone: "555-0199"), allergy_free: true)
    other = OrderParts::OneOrder.new(records, number, history: @history)

    assert_equal 2, records.customers.all.count { |customer| customer.name == "Imogen Vale" }
    assert_includes warnings_of(other), "Another customer is called Imogen Vale, with the phone 555-0101."
    other.change_customer(phone: "555-0200")

    assert_equal "555-0101", edit("Imogen Vale").order.customer.phone
  end

  def test_a_customer_s_phone_changes_on_all_their_orders_and_another_name_is_somebody_else
    edit("Imogen Vale").change_customer(phone: "555-0999")

    assert_equal ["555-0999"] * 2, records.orders.all.select { |order| order.customer.name == "Imogen Vale" }.map { |order| order.customer.phone }
    edit("Imogen Vale").change_customer(name: "Imogen Vail")

    assert_equal 1, records.orders.all.count { |order| order.customer.name == "Imogen Vale" }
  end

  def test_a_day_is_full_when_there_is_time_for_no_other_tier
    tomorrow = OnRecord.diary(records).day(DATE + 1)

    assert_equal 12, tomorrow.tiers
    assert tomorrow.full?
    assert_equal DATE + 2, OnRecord.diary(records).first_with_room(records.clock.today.next_day).date
    set_up.set_number(:tiers_a_day, 13)

    refute OnRecord.diary(records).day(DATE + 1).full?
  end

  def test_the_tasks_of_a_day_are_in_the_order_to_do_them
    tasks = OnRecord.diary(records).day(DATE).tasks

    assert_equal 12, tasks.size
    assert_equal tasks.map(&:at).sort, tasks.map(&:at)
    assert tasks.find { |task| task.order.customer.name == "Imogen Vale" && task.kind == "Bake" }.done?
  end

  def test_a_customer_is_known_once
    assert_equal 9, records.customers.all.size
  end

  def test_a_cake_goes_through_the_oven_and_on_to_be_decorated
    tobias.advance
    phase = -> { OnRecord.oven(records).batch(tobias.number).phase.then { |now| [now.kind, now.amount] } }

    assert_equal Stage::BAKING, tobias.order.stage
    assert_equal ["Preheat", 350], phase.call
    wait(14)

    assert_equal ["Bake", 35], phase.call
    wait(60)

    assert_equal Stage::DECORATING, tobias.order.stage
    assert_empty OnRecord.oven(records).batches
  end

  def test_a_cake_waits_while_the_oven_is_full
    waiting = records.orders.all.select { |order| order.stage == Stage::ORDERED }.map(&:number)
    3.times { oven.put_next_in }
    fourth = OrderParts::OneOrder.new(records, waiting[3], history: @history)

    assert_equal "The oven is full.", hindrance_of(fourth)
    assert_raises(RuntimeError) { fourth.advance }
    assert_equal Stage::ORDERED, OnRecord.order(records, waiting[3]).stage
  end

  def test_who_watches_hears_of_each_change
    heard = []
    records.bell.watch { |what| heard << what }
    tobias.change(paid: true)
    pantry.restock("Flour", 1)
    wait(1)

    assert_equal %i[orders pantry oven], heard
  end

  def test_money_has_a_comma_for_each_thousand
    assert_equal ["$0", "$999", "$3,079.05", "-$1,234,567"], [0, 999_00, 3079_05, -1_234_567_00].map { |cents| Bakery::Words.money(cents) }
  end

  def test_an_amount_has_its_unit
    assert_equal "12.5 lb", Bakery::Words.amount(12.5, "lb")
    assert_equal "190", Bakery::Words.amount(190, "")
  end
end
