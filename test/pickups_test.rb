# frozen_string_literal: true

# All pickups in a calendar of the owner's, on one device and on several. No test sees a calendar.
require "minitest/autorun"
require "tmpdir"
require_relative "filled_in"
require_relative "fake_calendars"
require_relative "fake_history"
require_relative "on_record"
require_relative "bakery_parts"
require_relative "order_parts"
require_relative "../lib/main/core"

class PickupsTest < Minitest::Test
  # The event of an order, as somebody adds it to a calendar themselves.
  def event_of(order)
    pickup = Bakery::Telling.pickup(order)
    Bakery::PickupEvent.new(pickup.order, Bakery::Presenters::ElsewherePresenter.new.event(pickup.found), pickup.starts, pickup.ends)
  end

  MORNING = Time.new(2027, 3, 1, 9)

  # A device of the owner's, with its bakery, its calendars, and how far it has sent its changes.
  Device = Struct.new(:records, :calendars, :pickups)

  def setup
    @clock = FakeClock.new(MORNING)
    @history = FakeHistory.new
    @phone = device
    BakeryParts.beginning(@phone.records).call
  end

  def device(calendars: FakeCalendars.new, owner: true)
    records = BakeryParts.empty(clock: @clock)
    pickups = Bakery::KeepPickups.new(calendars, Bakery::Presenters::ElsewherePresenter.new)
    pickups.about(records, owner:)
    Device.new(records, calendars, pickups).tap { calendars.run }
  end

  # Another device of the owner's, with the bakery of the phone.
  def second(**) = device(**).tap { |mac| sync_books(@phone, mac) }

  def sync_books(*devices)
    changes = devices.to_h { |one| [one, one.records.changes] }
    devices.each { |one| (devices - [one]).each { |other| one.records.receive(changes[other]) } }
    devices.each { |one| one.calendars.run }
  end

  def sync_calendars(*devices)
    written = devices.to_h { |one| [one, one.calendars.take_written] }
    devices.each do |one|
      (devices - [one]).each { |other| one.calendars.sync_in(written[other], other.calendars.list) }
      one.calendars.run
    end
  end

  def order(device = @phone, pickup: Time.new(2027, 3, 2, 16))
    customer = Bakery::Customer.new(name: "Ansel Birch", phone: "555-0199", allergies: ["Kiwi"])
    id = OrderParts.take(device.records, history: @history).call(customer:, pickup:, allergy_free: true).then { |key| OnRecord.order(device.records, key).id }
    device.calendars.run
    id
  end

  def change(device, id, &) = yield(OrderParts::OneOrder.new(device.records, id, history: @history)).then { device.calendars.run }
  def choose(device, calendar) = device.pickups.choose(calendar).then { device.calendars.run }
  def turn_off(device) = device.pickups.turn_off.then { device.calendars.run }

  # What is in the calendars of a device: each event's order, calendar, and hour of the pickup.
  def there(device = @phone) = device.calendars.events_by_key.values.map(&:kept).map { |one| [one.order, one.calendar, one.starts.day, one.starts.hour] }.sort

  def test_nothing_goes_into_a_calendar_before_an_owner_chooses_one
    order

    assert_equal [[], :off], [there, @phone.pickups.state]
  end

  def test_the_pickups_to_come_are_each_there_once_and_move_and_go_as_their_orders_do
    one = order
    passed = order(pickup: MORNING - 3600)
    choose(@phone, "work")
    two = order(pickup: Time.new(2027, 3, 3, 10))

    assert_equal [[one, "work", 2, 16], [two, "work", 3, 10]].sort, there
    refute_includes there.map(&:first), passed

    change(@phone, one) { |edit| edit.change(pickup: Time.new(2027, 3, 4, 12)) }
    change(@phone, two, &:cancel)

    assert_equal [[one, "work", 4, 12]], there
  end

  def test_the_event_of_a_pickup_that_has_passed_stays_as_it_was
    one = order
    choose(@phone, "work")
    was = @phone.calendars.events_by_key.values.map(&:kept)
    @clock.pass(3 * 24 * 60)
    change(@phone, one) { |edit| edit.change_cake(tiers: 3) }

    assert_equal was, @phone.calendars.events_by_key.values.map(&:kept)
  end

  def test_the_time_and_the_title_are_the_order_s_and_what_somebody_added_stays
    one = order
    choose(@phone, "work")
    key = @phone.calendars.events_by_key.keys.first
    @phone.calendars.by_hand(key, title: "Mine", starts: MORNING + 7200, note: "Bring the van")
    @phone.pickups.look
    @phone.calendars.run

    assert_equal [[one, "work", 2, 16]], there
    assert_equal "Bring the van", @phone.calendars.events_by_key[key].note
    assert_match(/\APickup: /, @phone.calendars.events_by_key[key].kept.title)

    @phone.calendars.remove(@phone.calendars.events_by_key[key].kept)
    @phone.pickups.look
    @phone.calendars.run

    assert_equal [[one, "work", 2, 16]], there
  end

  def test_turning_it_off_takes_the_app_s_events_away_and_nothing_else
    one = order
    choose(@phone, "work")
    @clock.pass(3 * 24 * 60)
    theirs = order(pickup: Time.new(2027, 3, 9, 9))
    @phone.calendars.add("home", nil, nil, event_of(OnRecord.order(@phone.records, one)))
    turn_off(@phone)

    assert_equal [[one, "home", 2, 16]], there
    refute_includes there.map(&:first), theirs
  end

  # However long ago it was: after years of orders, there are events that are older than EventKit
  # searches at once.
  def test_turning_it_off_takes_away_the_events_of_pickups_of_years_ago
    order
    choose(@phone, "work")
    @clock.pass(6 * 366 * 24 * 60)
    turn_off(@phone)

    assert_empty there
  end

  def test_one_that_somebody_added_is_theirs_where_there_is_no_calendar_for_it_to_join_the_others_in
    choose(@phone, "work")
    one = order
    two = order(pickup: Time.new(2027, 3, 3, 10))
    mac = second
    [one, two].each { |id| mac.calendars.add("home", nil, nil, event_of(OnRecord.order(mac.records, id))) }
    change(mac, one, &:cancel)

    assert_equal :elsewhere, mac.pickups.state
    assert_equal [[one, "home", 2, 16], [two, "home", 3, 10]].sort, there(mac)

    @phone.calendars.calendar_list.reject! { |calendar| calendar.id == "work" }
    @phone.calendars.events_by_key.clear
    @phone.calendars.add("home", nil, nil, event_of(OnRecord.order(@phone.records, two)))
    change(@phone, two, &:cancel)

    assert_equal :gone, @phone.pickups.state
    assert_equal [[two, "home", 3, 10]], there
  end

  def test_one_that_somebody_added_beside_the_app_s_stays_where_it_cannot_join
    one = order
    choose(@phone, "work")
    mac = second
    sync_calendars(@phone, mac)
    mac.calendars.calendar_list.reject! { |calendar| calendar.id == "work" }
    mac.calendars.memory = {}
    mac.calendars.add("home", nil, nil, event_of(OnRecord.order(mac.records, one)))
    mac.pickups.look
    mac.calendars.run

    assert_equal %w[home work], there(mac).map { |_, calendar| calendar }
  end

  def test_a_change_that_touches_no_pickup_does_not_search_the_calendars
    one = order
    choose(@phone, "work")
    before = @phone.calendars.searches
    change(@phone, one) { |edit| edit.change(notes: "Knock twice", discount: 10) }
    BakeryParts.set_up(@phone.records, history: @history).rename("Wren’s")
    @phone.calendars.run

    assert_equal before, @phone.calendars.searches
    change(@phone, one) { |edit| edit.change(pickup: Time.new(2027, 3, 5, 9)) }

    assert_equal before + 1, @phone.calendars.searches
    assert_equal [[one, "work", 5, 9]], there
  end

  def test_an_act_does_not_wait_for_the_calendars
    choose(@phone, "work")
    customer = Bakery::Customer.new(name: "Ansel Birch")
    OrderParts.take(@phone.records, history: @history).call(customer:, pickup: Time.new(2027, 3, 2, 16), allergy_free: true)

    assert_empty there
    @phone.calendars.run

    assert_equal 1, there.size
  end

  # What was found can be out of date by the time that it comes.
  def test_what_changes_in_the_calendars_while_they_are_searched_is_put_right_too
    choose(@phone, "work")
    one = order
    @phone.pickups.look
    # The search has begun, and has yet to say what it found.
    @phone.calendars.step
    @phone.calendars.by_hand(@phone.calendars.events_by_key.keys.first, starts: MORNING + 3600)
    @phone.calendars.changed
    @phone.calendars.run

    assert_equal [[one, "work", 2, 16]], there
  end

  def test_a_calendar_that_the_app_made_goes_once_it_is_empty
    order
    @phone.pickups.choose_new
    @phone.calendars.run

    assert_equal ["made"], there.map { |_, calendar| calendar }
    turn_off(@phone)

    assert_equal %w[home work], @phone.calendars.list.map(&:id)
  end

  def test_an_event_that_somebody_added_joins_them_and_is_there_once
    one = order
    @phone.calendars.add("home", nil, nil, event_of(OnRecord.order(@phone.records, one)))
    choose(@phone, "work")

    assert_equal [[one, "work", 2, 16]], there
  end

  def test_turning_it_off_on_one_device_is_the_end_of_it
    order
    choose(@phone, "work")
    mac = second
    sync_calendars(@phone, mac)
    turn_off(mac)
    sync_books(@phone, mac)
    sync_calendars(@phone, mac)

    assert_equal [[], [], :off], [there, there(mac), @phone.pickups.state]
  end

  def test_another_device_learns_the_calendar_from_the_events_and_adds_nothing_twice
    one = order
    choose(@phone, "work")
    mac = second

    assert_equal [:elsewhere, []], [mac.pickups.state, there(mac)]
    sync_calendars(@phone, mac)
    two = order(mac, pickup: Time.new(2027, 3, 3, 10))
    sync_books(@phone, mac)
    sync_calendars(@phone, mac)

    assert_equal [:keeping, "work"], [mac.pickups.state, mac.pickups.calendar.id]
    assert_equal [[one, "work", 2, 16], [two, "work", 3, 10]].sort, there
    assert_equal there, there(mac)
  end

  def test_two_devices_that_added_one_pickup_apart_leave_it_there_once
    choose(@phone, "work")
    one = order
    mac = second
    choose(mac, "work")
    sync_books(@phone, mac)
    3.times { sync_calendars(@phone, mac) }

    assert_equal [one], there.map(&:first)
    assert_equal there, there(mac)
  end

  # A calendar of Exchange gives an iPhone and a Mac other identifiers for the same events. What
  # stays of two has to be read in the event, or each takes away what the other keeps, for good.
  def test_two_devices_that_read_other_keys_keep_the_same_one_of_two_and_that_ends
    choose(@phone, "work")
    one = order
    mac = second(calendars: FakeCalendars.new(keys_of_its_own: true))
    sync_calendars(@phone, mac)
    two = order(pickup: Time.new(2027, 3, 3, 10))
    sync_books(@phone, mac)
    6.times { sync_calendars(@phone, mac) }

    assert_equal [one, two].sort, there.map(&:first)
    assert_equal there, there(mac)
    [@phone, mac].each { |device| assert_empty device.calendars.take_written }
  end

  # What a move that failed halfway leaves: two of one id, of which that of the choice stays.
  def test_of_the_two_that_a_move_left_the_one_of_the_choice_that_holds_stays
    one = order
    choose(@phone, "work")
    old = @phone.calendars.events_by_key.values.first.kept
    choose(@phone, "home")
    @phone.calendars.add("work", old.choice, old.id, event_of(OnRecord.order(@phone.records, one)))
    @phone.pickups.look
    @phone.calendars.run

    assert_equal [[one, "home", 2, 16]], there
  end

  def test_two_that_somebody_added_and_that_nothing_tells_apart_become_one
    one = order
    mac = second(calendars: FakeCalendars.new(keys_of_its_own: true))
    2.times { @phone.calendars.add("home", nil, nil, event_of(OnRecord.order(@phone.records, one))) }
    sync_calendars(@phone, mac)
    choose(@phone, "work")
    sync_books(@phone, mac)
    6.times { sync_calendars(@phone, mac) }

    assert_equal [[one, "work", 2, 16]], there
    assert_equal there, there(mac)
  end

  def test_the_one_that_somebody_added_stays_rather_than_the_one_that_the_app_made
    one = order
    choose(@phone, "work")
    @phone.calendars.add("home", nil, nil, event_of(OnRecord.order(@phone.records, one)))
    added = @phone.calendars.events_by_key.keys.last
    @phone.pickups.look
    @phone.calendars.run

    assert_equal [added], @phone.calendars.events_by_key.keys
    assert_equal [[one, "work", 2, 16]], there
  end

  def test_the_last_choice_counts_and_moves_the_pickups_there
    one = order
    choose(@phone, "work")
    mac = second
    sync_calendars(@phone, mac)
    choose(mac, "home")
    sync_books(@phone, mac)
    2.times { sync_calendars(@phone, mac) }

    assert_equal [[one, "home", 2, 16]], there
    assert_equal there, there(mac)
  end

  # Events can sync before the bakery does. The device that doesn't know the choice yet leaves them.
  def test_a_device_that_is_behind_leaves_alone_what_a_later_choice_put_there
    one = order
    choose(@phone, "work")
    mac = second
    sync_calendars(@phone, mac)
    choose(mac, "home")
    sync_calendars(@phone, mac)

    assert_equal [[one, "home", 2, 16]], there
    sync_books(@phone, mac)
    sync_calendars(@phone, mac)

    assert_equal [[one, "home", 2, 16]], there(mac)
  end

  def test_a_choice_made_while_no_pickup_is_to_come_is_not_undone_by_an_older_one
    choose(@phone, "work")
    mac = second
    choose(mac, "work")
    choose(mac, "home")
    sync_books(@phone, mac)

    assert_equal :elsewhere, @phone.pickups.state
    one = order

    assert_empty there
    sync_books(@phone, mac)
    sync_calendars(@phone, mac)

    assert_equal [[one, "home", 2, 16]], there
  end

  def test_an_order_that_a_device_has_never_heard_of_keeps_its_event
    choose(@phone, "work")
    mac = second
    choose(mac, "work")
    one = order(mac)
    sync_calendars(@phone, mac)

    assert_equal [one], there.map(&:first)
  end

  def test_without_leave_a_device_takes_no_part_and_asks_only_when_somebody_has_it_ask
    choose(@phone, "work")
    order
    mac = second(calendars: FakeCalendars.new(standing: :unasked))

    assert_equal [:unasked, 0, []], [mac.pickups.state, mac.calendars.asked, there(mac)]
    mac.pickups.ask
    mac.calendars.run

    assert_equal 1, mac.calendars.asked
  end

  def test_a_calendar_that_was_deleted_is_not_made_again
    order
    @phone.pickups.choose_new
    @phone.calendars.run
    @phone.calendars.calendar_list.reject! { |one| one.id == "made" }
    @phone.calendars.events_by_key.clear
    order

    assert_equal [:gone, [], %w[home work]], [@phone.pickups.state, there, @phone.calendars.list.map(&:id)]
  end

  def test_going_to_an_empty_bakery_takes_the_events_away
    order
    choose(@phone, "work")
    empty = BakeryParts.empty(clock: @clock)
    @phone.pickups.about(empty)
    @phone.calendars.run

    assert_empty there
  end

  def test_the_bakery_of_another_s_leaves_the_calendars_alone
    order
    choose(@phone, "work")
    guest = device(calendars: @phone.calendars, owner: false)

    refute_predicate guest.pickups, :owner?
    assert_equal 1, there.size
  end

  def view(device) = FilledIn.new(Bakery::Around.pickup_calendar(device.pickups))

  def test_turning_it_on_asks_for_leave_and_is_done_once_a_calendar_is_chosen
    @phone = device(calendars: FakeCalendars.new(standing: :unasked))
    BakeryParts.beginning(@phone.records).call
    offered = []
    view(@phone).turn_on { offered << view(@phone).choices }
    @phone.calendars.run

    assert_equal [1, [[["home", "Home (iCloud)"], ["work", "Work (iCloud)"]]]], [@phone.calendars.asked, offered]
    assert_equal [false, "None"], [view(@phone).on, view(@phone).calendar]
    view(@phone).choose("work")
    @phone.calendars.run

    assert_equal [true, "Work (iCloud)", nil, nil], [view(@phone).on, view(@phone).calendar, view(@phone).why_not, view(@phone).way_on]
    view(@phone).turn_off

    refute view(@phone).on
  end

  def test_whoever_says_no_is_told_where_to_change_that_and_is_not_asked_again
    @phone = device(calendars: FakeCalendars.new(standing: :unasked))
    @phone.calendars.says = :refused
    offered = []
    2.times { view(@phone).turn_on { offered << true } }
    @phone.calendars.run

    assert_equal [1, []], [@phone.calendars.asked, offered]
    assert_equal :settings, view(@phone).way_on
    assert_match(/Allow it in the settings of the device/, view(@phone).why_not)
  end

  def test_what_stands_in_the_way_is_said_beside_the_switch
    choose(@phone, "work")
    order
    unasked = second(calendars: FakeCalendars.new(standing: :unasked))
    unseen = second

    assert_equal [:ask, :unasked], [view(unasked).way_on, unasked.pickups.state]
    assert_match(/once Cakery may see/, view(unasked).why_not)
    assert_match(/chosen on another device/, view(unseen).why_not)
    without = Looking.at(Bakery::Around.pickup_calendar(Bakery::KeepPickups.new(nil)))

    assert_equal [false, nil], [without.possible, without.way_on]
    assert_equal "This copy of Cakery can’t use your calendars. Ask whoever set it up for one that can. You can still add a pickup by itself, with Add to Calendar in the menu of its order.", without.why_not
  end

  def test_the_bakery_that_is_open_says_whether_its_pickups_are_this_device_s_to_keep
    Dir.mktmpdir do |folder|
      bakeries = Bakery::Bakeries.new(folder)
      pickups = Bakery::KeepPickups.new(FakeCalendars.new, Bakery::Presenters::ElsewherePresenter.new)
      bakery = Bakery::OpenBakery.new(bakeries.keeper, sample: nil, bakeries:, pickups:)
      bakery.open

      assert_predicate pickups, :owner?
      bakery.go_to(bakeries.join(Bakery::Membership.new(zone: "Bakery", owner: "ada", me: "ben", name: "Ada’s", may_change: true)))

      refute_predicate pickups, :owner?
      bakery.open

      refute_predicate pickups, :owner?
      bakery.keeper.close
    end
  end

  # Guests get the bakery, so nothing of the calendar goes into it, such as its name.
  def test_the_bakery_has_no_name_of_a_calendar
    choose(@phone, "work")

    assert_equal %w[pickups_calendar pickups_on], @phone.records.changes.to_a.last.writes.values.flat_map(&:keys).sort
    kept = OnRecord.fields(@phone.records, *Bakery::Settings::PLACE)["pickups_calendar"]

    assert_equal %w[id made replaced], kept.keys.sort
    refute_includes kept.values.flatten, "work"
  end
end
