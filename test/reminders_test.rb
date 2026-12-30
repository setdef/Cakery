# frozen_string_literal: true

# What somebody hears of while the app is closed, and that it is always what is so.
require "minitest/autorun"
require_relative "fake_history"
require_relative "fake_notifications"
require_relative "on_record"
require_relative "bakery_parts"
require_relative "order_parts"
require_relative "../lib/main/core"

class RemindersTest < Minitest::Test
  MORNING = Time.new(2027, 3, 1, 9)

  def setup
    @clock = FakeClock.new(MORNING)
    @records = BakeryParts.empty(clock: @clock)
    BakeryParts.beginning(@records).call
    @history = FakeHistory.new
    @system = FakeNotifications.new(@clock)
  end

  # Somebody who hears of all of it.
  def staff(system = @system, records = @records)
    @staff ||= Bakery::RemindStaff.new(system, Bakery::Presenters::ElsewherePresenter.new).tap do |staff|
      staff.about(records)
      staff.history = @history
      %i[cakes pickups].each { |what| staff.hear_of(what, true) }
    end
  end

  # An order, by its id.
  def order(name = "Ansel Birch", pickup: Time.new(2027, 3, 1, 16), **)
    customer = Bakery::Customer.new(name:, phone: "555-0199", allergies: ["Kiwi"])
    OrderParts.take(@records, history: @history).call(customer:, pickup:, notes: "Kiwi is dangerous", **, allergy_free: true).then { |key| OnRecord.order(@records, key).id }
  end

  def edit(id) = OrderParts::OneOrder.new(@records, id, history: @history)
  def bake(id) = edit(id).advance(settled: true)
  def waiting = @system.waiting.map { |one| [one.kind, one.at] }
  def shown = @system.pass.shown.map(&:kind)

  # What a cake takes in an oven that nobody has set, in minutes.
  BAKING = Bakery::OvenSetting::PHASES.sum(&:minutes)

  def pass(minutes)
    @clock.pass(minutes)
    @system.pass
  end

  def test_an_order_that_somebody_wants_to_see_is_shown_once_there_is_a_screen
    staff = Bakery::RemindStaff.new(nil)
    id = order
    staff.follow(id)
    shown = []
    staff.about(@records)
    staff.when_opened { |order| shown << order }

    assert_equal [id], shown
  end

  def test_a_link_to_an_order_that_the_bakery_does_not_have_says_so
    staff = Bakery::RemindStaff.new(nil)
    staff.about(@records)
    shown = []
    missing = 0
    staff.when_missing { missing += 1 }
    staff.when_opened { |order| shown << order }
    staff.follow("unheard-of")
    staff.show("unheard-of")

    assert_equal [[], 1], [shown, missing]
  end

  def test_nobody_is_asked_or_told_anything_before_they_choose_to_be
    bake(order)
    Bakery::RemindStaff.new(@system, Bakery::Presenters::ElsewherePresenter.new).about(@records)

    assert_equal [0, []], [@system.asked, waiting]
  end

  def test_somebody_hears_of_a_cake_at_the_minute_that_it_is_done_and_of_a_pickup_before_it
    staff
    bake(order)

    assert_equal [["cake", MORNING + (BAKING * 60)], ["pickup", Time.new(2027, 3, 1, 15)]], waiting
    assert_equal 1, @system.asked
  end

  def test_it_says_which_cake_and_nothing_that_is_nobody_else_s_business
    staff
    bake(id = order)
    edit(id).change_cake(message: "Happy 40th")

    assert_equal ["A Cake Is Done", "Pickup at 4:00 PM"], @system.waiting.map(&:title)
    assert_equal ["1 tier, round, Vanilla. Order 1."], @system.waiting.map(&:text).uniq
  end

  def test_a_pickup_of_another_day_has_its_day
    order(pickup: Time.new(2027, 3, 2, 8))
    staff.ahead = 24 * 60

    assert_equal [[Time.new(2027, 3, 1, 8), "Pickup on Tue, Mar 2 at 8:00 AM"]], staff.reminders.map { |one| [one.at, one.title] }
  end

  def test_the_kinds_say_what_somebody_can_answer
    staff

    assert_equal({ "cake" => ["It’s Out", "Bake 5 More Minutes", "Bake 10 More Minutes"], "cake to look at" => [], "pickup" => [] }, @system.kinds.transform_values { |kind| kind.answers.values })
  end

  # Each thing that makes a time wrong, whoever does it.
  def test_nobody_is_told_of_a_time_that_is_no_longer_so
    staff
    changes = { "taken out early" => ->(id) { edit(id).advance(settled: true) }, "canceled" => ->(id) { edit(id).cancel }, "baked anew" => ->(id) { edit(id).change_cake(tiers: 2) }, "undone" => ->(_id) { @history.undo } }
    changes.each_with_index do |(what, act), index|
      bake(id = order("Guest #{index}"))
      act.call(id)

      refute_includes waiting.map(&:first), "cake", what
    end
  end

  def test_a_pickup_that_was_moved_or_is_over
    staff
    id = order
    edit(id).change(pickup: Time.new(2027, 3, 1, 17, 30))

    assert_equal [["pickup", Time.new(2027, 3, 1, 16, 30)]], waiting
    pass(8 * 60)

    assert_equal ["pickup"], shown
    4.times { edit(id).advance(settled: true) }

    assert_empty shown
  end

  def test_what_another_device_did_counts_as_much
    staff
    bake(id = order)
    other = BakeryParts.empty(clock: @clock)
    other.receive(@records.changes.to_a)
    pass(BAKING)

    assert_equal ["cake"], shown
    known = other.changes.to_a.size
    OrderParts.answers(other, history: FakeHistory.new).answer(id, "out")
    @records.receive(other.changes.to_a.drop(known))

    assert_empty shown
  end

  def test_a_cake_that_is_done_stays_on_the_screen_until_somebody_says_that_it_is_out
    staff
    bake(order)
    pass(BAKING)
    staff.about(@records)
    @records.orders.look_at_the_clock

    assert_equal ["cake"], shown
    assert @system.answer(@system.shown.first, "out")
    assert_equal [Bakery::Stage::DECORATING, [], ["pickup"]], [@records.orders.all.first.stage, shown, waiting.map(&:first)]
  end

  def test_a_cake_that_needs_more_minutes_is_back_in_the_oven_for_as_many
    staff
    bake(id = order)
    pass(BAKING + 3.6)
    @records.orders.look_at_the_clock

    assert @system.answer(@system.shown.first, "5")
    assert_equal [Bakery::Stage::BAKING, 5], [OnRecord.order(@records, id).stage, OnRecord.oven(@records).batches.first.left]
    assert_includes waiting, ["cake", @clock.call + (5 * 60)]
    pass(5)

    assert_equal ["cake"], shown
  end

  def test_an_answer_can_be_undone
    staff
    bake(id = order)
    pass(BAKING)
    @system.answer(@system.shown.first, "out")

    assert_equal "Take out of Oven", @history.acts.last.first
    @history.undo

    assert @records.orders.in_oven?(id)
  end

  def test_an_answer_that_comes_too_late_changes_nothing
    staff
    bake(id = order)
    pass(BAKING)
    late = @system.shown.first
    2.times { edit(id).advance(settled: true) }
    before = OnRecord.order(@records, id)

    %w[out 5].each { |answer| assert @system.answer(late, answer) }
    assert_equal before, OnRecord.order(@records, id)
  end

  def test_an_answer_that_starts_the_app_waits_for_the_bakery
    staff
    bake(id = order)
    pass(BAKING)
    @staff = nil
    again = Bakery::RemindStaff.new(@system, Bakery::Presenters::ElsewherePresenter.new)
    called = 0
    again.when_answered { called += 1 }

    refute @system.answer(@system.shown.first, "out")
    assert_equal 1, called
    again.about(@records)

    refute @records.orders.in_oven?(id)
    assert_empty @system.waiting.map(&:kind) - ["pickup"]
  end

  def test_somebody_who_opens_one_sees_its_order_as_soon_as_there_is_a_screen
    staff
    id = order
    @system.answer(@system.waiting.first, :open)
    seen = []
    staff.when_opened { |order| seen << order }

    assert_equal [id], seen
    @system.answer(Bakery::RemindStaff::Reminder.new(kind: "pickup", order: "gone", at: MORNING, by_clock: true, title: "", text: ""), :open)

    assert_equal [id], seen
  end

  def test_somebody_who_may_only_look_can_not_answer
    staff
    bake(id = order)
    @records.instance_variable_get(:@book).may_change = false
    @records.read_again

    assert_includes waiting.map(&:first), "cake to look at"
    pass(BAKING)
    @system.answer(@system.shown.first, "out")

    assert @records.orders.in_oven?(id)
  end

  def test_the_sample_makes_none
    sample = Bakery::Sample.records(MORNING.to_date, clock: @clock)
    staff(@system, sample)
    OrderParts.oven(sample, history: @history).put_next_in

    assert_equal [[], true], [waiting, staff.sample?]
  end

  def test_turning_it_off_takes_all_of_it_away
    staff
    bake(order)
    pass(BAKING)
    %i[cakes pickups].each { |what| staff.hear_of(what, false) }

    assert_equal [[], [], { "cakes" => false, "pickups" => false, "ahead" => 60 }], [waiting, shown, @system.wishes]
  end

  def test_somebody_who_goes_to_another_bakery_or_is_taken_out_of_one_has_nothing_of_it
    staff
    order
    staff.about(nil)

    assert_empty waiting
    order("Not Here")

    assert_empty waiting
  end

  def test_nothing_of_the_customer_is_there
    staff
    bake(id = order)
    edit(id).change_customer(name: "Ansel Kiwi")

    ["Ansel", "Kiwi", "555", "$"].each { |word| assert(@system.waiting.none? { |one| "#{one.title} #{one.text}".include?(word) }, word) }
  end

  def test_whoever_is_at_work_in_the_app_is_told_there_until_they_have_seen_to_it
    staff
    told = 0
    staff.when_told { told += 1 }
    bake(id = order)
    @clock.pass(BAKING)
    before = told
    @system.tell_the_app

    assert_operator told, :>, before
    assert_equal [[["cake", id]], [], Bakery::Stage::DECORATING], [staff.due.map { |one, order| [one.kind, order.id] }, @system.shown, OnRecord.order(@records, id).stage]
    staff.give(staff.due.first.first.id, "5")

    assert_equal [[], 5], [staff.due, OnRecord.oven(@records).batches.first.left]
  end

  def test_what_somebody_put_away_can_be_said_in_the_app_all_the_same
    staff
    bake(id = order)
    answers = OrderParts.answers(@records, history: @history)

    assert_equal %w[5 10], answers.to(id)
    @clock.pass(BAKING)
    @system.tell_the_app
    staff.put_away(staff.due.first.first.id)

    assert_equal [[], %w[out 5 10]], [staff.due, answers.to(id)]
    answers.answer(id, "10")

    assert_equal 10, OnRecord.oven(@records).batches.first.left
    answers.answer(id, "twenty")

    assert_equal 10, OnRecord.oven(@records).batches.first.left
  end

  def test_whoever_says_no_hears_nothing_until_they_allow_it_elsewhere
    @system.says = :refused
    order
    heard = 0
    staff.when_changed { heard += 1 }
    staff.hear_of(:cakes, true)

    assert_equal [1, true, false, []], [@system.asked, staff.refused?, staff.hears_of?(:cakes), waiting]
    @system.standing = :allowed
    staff.look

    assert_equal [true, ["pickup"]], [staff.hears_of?(:cakes), waiting.map(&:first)]
    assert_operator heard, :>, 1
  end

  def test_an_app_that_the_system_asks_nobody_for
    @system.says = :unasked

    assert_equal [false, false, false], [staff.possible?, staff.refused?, staff.hears_of?(:cakes)]
  end

  def test_what_somebody_chose_is_there_the_next_time
    staff.ahead = 90.4
    again = Bakery::RemindStaff.new(@system, Bakery::Presenters::ElsewherePresenter.new)

    assert_equal [true, true, 90], [again.hears_of?(:cakes), again.hears_of?(:pickups), again.ahead]
    again.ahead = 0

    assert_equal 1, again.ahead
  end

  def test_a_device_that_can_not_show_any
    staff = Bakery::RemindStaff.new(nil)
    staff.about(@records)
    staff.hear_of(:cakes, true)
    staff.look

    assert_equal [false, false, []], [staff.possible?, staff.hears_of?(:cakes), staff.reminders]
  end

  def test_the_first_ones_go_to_the_system_and_the_others_follow
    staff
    70.times { |day| order("Guest #{day}", pickup: Time.new(2027, 3, 1, 16) + (day * 24 * 60 * 60)) }

    assert_equal [60, Time.new(2027, 3, 1, 15)], [waiting.size, waiting.first.last]
    pass(5 * 24 * 60)
    @records.orders.look_at_the_clock

    assert_equal [60, ["pickup"]], [waiting.size, shown.uniq]
    assert_equal 1, @system.shown.size
  end

  # Clocks go forward on March 14, 2027, in most of the United States.
  def test_midnight_and_summer_time
    zone = ENV.fetch("TZ", nil)
    ENV["TZ"] = "America/Chicago"
    @clock = FakeClock.new(Time.new(2027, 3, 13, 23, 30))
    @records = BakeryParts.empty(clock: @clock)
    BakeryParts.beginning(@records).call
    @system = FakeNotifications.new(@clock)
    staff
    { "Preheat" => nil, "Bake" => 240, "Cool" => nil }.each { |kind, amount| OrderParts.oven(@records, history: @history).set(kind, amount) }
    bake(order(pickup: Time.new(2027, 3, 14, 12)))

    assert_equal [["cake", Time.new(2027, 3, 14, 4, 30)], ["pickup", Time.new(2027, 3, 14, 11)]], waiting
  ensure
    ENV["TZ"] = zone
  end
end
