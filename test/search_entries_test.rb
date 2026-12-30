# frozen_string_literal: true

# What of the bakery the system's search finds, with no screen and no search.
require "minitest/autorun"
require_relative "showpiece_parts"
require_relative "forgotten"
require_relative "fake_history"
require_relative "on_record"
require_relative "bakery_parts"
require_relative "order_parts"
require_relative "../lib/main/core"
require_relative "../lib/bakery/search/search_entries"

class SearchEntriesTest < Minitest::Test
  DATE = Date.new(2027, 3, 1)

  # A keeper that forgets in a book that nothing keeps.
  Keeper = Data.define(:records, :book) do
    def forget(act, things) = records.write(act, Bakery::Forgetting.of(book.facts, things))
  end

  def setup
    @clock = FakeClock.new(Time.new(2027, 3, 1, 9))
    @book = Bakery::Book.new(clock: @clock)
    @records = BakeryParts.empty(@book, clock: @clock)
    Bakery::Sample.visit(@records, DATE)
    @history = FakeHistory.new
    @entries = Bakery::SearchEntries.new(Bakery::Presenters::ElsewherePresenter.new, orders: @records.orders, customers: @records.customers, showpieces: @records.showpieces, clock: @records.clock)
  end

  # What may be found, as the kind and the id of each.
  def found = @entries.candidates.flat_map { |kind, ids| ids.filter_map { |id| [kind, id] if @entries.of(kind, id) } }

  def take(name, pickup: Time.new(2027, 3, 5, 12))
    draft = OrderParts.draft(@records, history: @history)
    draft.change_customer(name:, phone: "555-0142", allergies: ["Wheat"])
    draft.change_cake(flavors: ["Lemon"], message: "Happy 40th")
    draft.change(notes: "Leave at the back door", pickup:)
    OnRecord.order(@records, draft.write_down)
  end

  def test_the_sample_never_leaves_the_app
    assert_empty found
  end

  def test_an_order_is_told_by_its_customer_its_day_and_its_number
    order = take("Ansel Birch")
    entry = @entries.of("order", order.id)

    assert_equal ["Ansel Birch", "Order #{order.label} · Fri, Mar 5, 2027 · #{Bakery::Words.size(order.cake)}, Lemon"], [entry.title, entry.text]
    assert_equal ["Ansel Birch", order.label, "Happy 40th", "Lemon"], entry.words
    assert_equal Bakery::Telling.look(order.cake), entry.cake
  end

  def test_nothing_private_is_in_what_the_search_gets
    order = take("Ansel Birch")
    said = found.map { |key| @entries.of(*key).to_h.except(:cake).inspect }.join

    ["555-0142", "Wheat", "back door", "$"].each { |private| refute_includes said, private }
    assert_includes found, ["order", order.id]
    assert_includes found, ["customer", order.customer.id]
  end

  def test_a_canceled_order_says_so
    order = take("Ansel Birch")
    OrderParts::OneOrder.new(@records, order.id, history: @history).cancel

    assert_includes found, ["order", order.id]
    assert @entries.of("order", order.id).text.end_with?(" · Canceled")
  end

  def test_an_order_of_next_year_ranks_above_one_of_this_year
    before = take("Ansel Birch")
    after = take("Ansel Birch", pickup: Time.new(2028, 3, 5, 12))

    assert_operator @entries.of("order", after.id).rank, :>, @entries.of("order", before.id).rank
    assert_includes 0.0..100.0, @entries.of("order", after.id).rank
  end

  def test_an_order_that_was_picked_up_over_a_year_ago_goes_without_its_drawing
    order = take("Ansel Birch")
    @clock.pass(400 * 24 * 60)

    assert_nil @entries.of("order", order.id).cake
  end

  def test_a_customer_is_told_by_their_name
    order = take("Ansel Birch")
    entry = @entries.of("customer", order.customer.id)

    assert_equal ["Ansel Birch", "Customer", ["Ansel Birch"], nil], [entry.title, entry.text, entry.words, entry.cake]
  end

  def test_a_showpiece_is_told_by_its_name_and_its_cake
    cake = take("Ansel Birch").cake
    id = ShowpieceParts.show(@records, cake, name: "Sunflower", history: @history)
    entry = @entries.of("idea", id)

    assert_equal ["Sunflower", "Showpiece · #{Bakery::Words.size(cake)}, Lemon", Bakery::Telling.look(cake)], [entry.title, entry.text, entry.cake]
    assert_includes found, ["idea", id]
  end

  def test_what_is_gone_has_no_entry
    order = take("Ansel Birch")
    @history.undo

    assert_nil @entries.of("order", order.id)
    assert_nil @entries.of("customer", order.customer.id)
    assert_nil @entries.of("idea", "nothing")
    assert_empty found
  end

  def test_a_customer_who_is_forgotten_is_gone_from_the_order_too
    order = take("Ansel Birch")
    Forgotten.call(@records, Keeper.new(@records, @book), order.customer.id)
    entry = @entries.of("order", order.id)

    assert_nil @entries.of("customer", order.customer.id)
    refute_includes entry.to_h.except(:cake).inspect, "Ansel"
    refute_includes entry.words, "Happy 40th"
  end
end
