# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

# The pickup of an order as an event for somebody's calendar. No test here sees a calendar.
require "minitest/autorun"
require "tmpdir"
require_relative "order_parts"
require_relative "fake_history"
require_relative "../lib/main/core"
require_relative "../lib/screens/macos/pickup_file"
require_relative "nothing_unheard"
require_relative "on_record"
require_relative "bakery_parts"

class CalendarTest < Minitest::Test
  MORNING = Time.new(2027, 3, 1, 9)

  def setup
    @clock = FakeClock.new(MORNING)
    @book = Bakery::Book.new(clock: @clock)
    @records = BakeryParts.empty(@book, clock: @clock)
    BakeryParts.beginning(@records).call
    @history = FakeHistory.new
  end

  def order(pickup: Time.new(2027, 3, 1, 16))
    customer = Bakery::Customer.new(name: "Ansel Birch", phone: "555-0199", allergies: ["Kiwi"])
    OrderParts.take(@records, history: @history).call(customer:, pickup:, notes: "Kiwi is dangerous", allergy_free: true).then { |key| OnRecord.order(@records, key).id }
  end

  def edit(id) = OrderParts::OneOrder.new(@records, id, history: @history)
  def event(id) = OrderParts.pickup_event(edit(id))

  def test_the_event_tells_the_cake_and_the_number_of_its_order_and_nothing_of_the_customer
    id = order
    cake = OnRecord.order(@records, id).cake

    entry = event(id).entry

    assert_equal "Pickup: #{Bakery::Words.to_find(Bakery::Telling.to_find(OnRecord.order(@records, id)))}", entry.title
    assert_equal [Time.new(2027, 3, 1, 16), Time.new(2027, 3, 1, 16, 30)], [entry.starts, entry.ends]
    assert_includes entry.title, cake.flavors.first
    assert_includes entry.title, "Order #{OnRecord.order(@records, id).label}"
    ["Ansel", "Birch", "555", "Kiwi", "$"].each { |private| refute_includes entry.to_h.to_s, private }
  end

  def test_only_a_pickup_that_is_still_to_come_can_go_into_a_calendar
    canceled = order.tap { |id| edit(id).cancel }
    handed_over = order.tap { |id| 4.times { edit(id).advance(settled: true) } }
    passed = order(pickup: Time.new(2027, 3, 1, 8))

    assert_equal [nil, nil, nil], [canceled, handed_over, passed].map { |id| event(id).entry }
    assert_equal [nil, nil, nil], [canceled, handed_over, passed].map { |id| event(id).hindrance }
  end

  def test_whoever_may_only_look_can_put_a_pickup_into_their_calendar
    id = order
    @book.may_change = false

    refute OrderParts.now(edit(id)).may_change
    refute_nil event(id).entry
  end

  def test_nothing_of_the_sample_leaves_the_app_and_it_says_why
    Bakery::Sample.visit(@records, MORNING.to_date)
    sample = @records.orders.unfinished.find { |order| @records.orders.sample?(order.id) && order.pickup > @records.clock.now }

    assert_nil event(sample.id).entry
    assert_equal "Sample orders stay in the app.", event(sample.id).hindrance
  end

  def test_a_mac_hands_its_calendar_app_a_file_with_the_pickup_on_the_bakery_s_clock
    id = order
    Dir.mktmpdir do |folder|
      handed = []
      taken = Bakery::MacOS::PickupFile.new(open: ->(path) { handed << File.read(path) }, folder:).hand_over(event(id).entry)
      lines = handed.first.gsub("\r\n ", "").split("\r\n")

      assert taken
      assert_includes lines, "DTSTART:20270301T160000"
      assert_includes lines, "DTEND:20270301T163000"
      assert_includes lines, "URL:com.setdef.step.example.bakery:pickup/#{id}"
      assert_includes lines, "SUMMARY:#{event(id).entry.title.gsub(',') { '\,' }}"
      assert_empty(lines.grep(/\ADESCRIPTION/))
    end
  end

  # RFC 5545 has lines of 75 bytes at most, and marks a comma, a semicolon, and a backslash.
  def test_a_long_title_goes_on_in_the_next_line_without_cutting_a_character
    title = "#{'Crème brûlée, ' * 12}a\\b;c\nd"
    file = Bakery::CalendarFile.of(title:, starts: MORNING, ends: MORNING, url: "a:b", uid: "one", made: MORNING)

    assert(file.split("\r\n").all? { |line| line.bytesize <= 75 && line.valid_encoding? })
    assert_includes file.gsub("\r\n ", ""), "SUMMARY:#{'Crème brûlée\, ' * 12}a\\\\b\\;c\\nd\r\n"
    assert file.end_with?("END:VCALENDAR\r\n")
  end
end
