# frozen_string_literal: true

# The sample stays on the device that somebody looks around on, and what they enter
# beside it reaches the others whole.
require "minitest/autorun"
require_relative "pantry_parts"
require_relative "fake_history"
require_relative "on_record"
require_relative "bakery_parts"
require_relative "order_parts"
require_relative "../lib/main/core"

class ShareableTest < Minitest::Test
  NINE = Time.new(2027, 3, 1, 9)

  def setup
    @book = Bakery::Book.new(clock: -> { NINE })
    @records = open(@book)
    @history = FakeHistory.new
    Bakery::Sample.visit(@records, NINE.to_date)
  end

  def open(book) = BakeryParts.empty(book, clock: -> { NINE })
  def sample_order = @records.orders.all.find { |order| order.customer.name == "Imogen Vale" }
  def edit(id) = OrderParts::OneOrder.new(@records, id, history: @history)
  def take_order(customer) = OrderParts.take(@records, history: @history).call(customer:, received: 10_00, allergy_free: true)

  # Another device, with what this one shares.
  def elsewhere
    BakeryParts.keep_customers(@records).call
    shareable = Bakery::Shareable.new
    Bakery::Book.new.tap { |book| book.receive(@book.changes.filter_map { |change| shareable.call(change) }) }
  end

  def test_nothing_of_the_sample_is_shared_whatever_somebody_does_with_it
    edit(sample_order.id).take_payment(5_00)
    edit(sample_order.id).change(notes: "Call first", customer: Bakery::Customer.new(name: "Imogen Vale", id: "imogen", phone: "555-0177"))
    edit(sample_order.id).cancel
    BakeryParts.sample(@records, history: @history).call
    @history.undo
    book = elsewhere

    %w[order customer payment delivery].each { |kind| assert_empty book.facts.all(kind), kind }
    assert_equal 5, open(book).flavors.all.size
  end

  def test_an_order_beside_the_sample_is_shared_with_its_payment
    id = take_order(Bakery::Customer.new(name: "Ansel Birch"))
    records = open(elsewhere)

    assert_equal [id], records.orders.all.map(&:id)
    assert_equal ["Ansel Birch", 10_00], [OnRecord.order(records, id).customer.name, OnRecord.order(records, id).received]
  end

  def test_a_customer_of_the_sample_is_shared_whole_with_an_order_that_somebody_entered
    id = take_order(sample_order.customer)
    records = open(elsewhere)

    assert_equal [id], records.orders.all.map(&:id)
    assert_equal ["Imogen Vale", "555-0101"], OnRecord.order(records, id).customer.then { |one| [one.name, one.phone] }
    refute_predicate BakeryParts.sample(records, history: @history), :any?
  end

  def test_what_changes_about_that_customer_later_is_shared_too
    id = take_order(sample_order.customer)
    elsewhere
    edit(id).change_customer(phone: "555-0177")
    BakeryParts.sample(@records, history: @history).call

    assert_equal "555-0177", OnRecord.order(open(elsewhere), id).customer.phone
    assert_equal ["Imogen Vale"], @records.customers.all.map(&:name)
  end

  def pantry(records = @records) = PantryParts.stock(records, history: @history)
  def flour(records = @records) = records.shelves.pantry.on_shelf("Flour")
  def delete_sample = BakeryParts.sample(@records, history: @history).call

  # A count says what somebody saw, whatever came and went in the sample.
  def test_a_count_stays_true_without_the_sample_and_with_it_again
    pantry.restock("Flour", 7)
    pantry.count("Flour", 12.5)

    assert_equal [12.5, 12.5], [flour, flour(open(elsewhere))]
    delete_sample

    assert_equal [12.5, 12.5], [flour, flour(open(elsewhere))]
    @history.undo

    assert_equal [12.5, 12.5], [flour, flour(open(elsewhere))]
  end

  def test_what_is_entered_after_a_count_changes_it_alike_everywhere
    pantry.count("Flour", 12.5)
    edit(take_order(Bakery::Customer.new(name: "Ansel Birch"))).advance
    pantry.restock("Flour", 5)
    pantry.lose("Flour", 0.5)

    assert_equal [16, 16], [flour, flour(open(elsewhere))]
    delete_sample

    assert_equal 16, flour
  end

  def test_another_count_takes_the_place_of_the_first
    pantry.count("Flour", 12.5)
    edit(@records.orders.unfinished.find { |order| order.waits? && order.cake.takes.key?("flour") }.id).advance
    pantry.count("Flour", 9)
    delete_sample

    assert_equal [9, 9], [flour, flour(open(elsewhere))]
  end

  def test_undoing_a_count_shares_nothing_of_the_sample
    before = flour
    pantry.count("Flour", 12.5)
    @history.undo

    assert_equal before, flour
    assert_empty elsewhere.facts.all("delivery")
    @history.undo

    assert_equal 12.5, flour
    assert_empty elsewhere.facts.all("delivery")
    delete_sample

    assert_equal 12.5, flour
  end

  # Another device gives out numbers that the sample has here.
  def test_an_order_that_was_entered_is_called_the_same_with_the_sample_and_without_it
    phone = Bakery::Book.new
    phone.write("New Order", { %w[order zzz] => { **@book.facts[%w[order sample-2]], "sample" => nil, "customer" => "c1" } })
    @records.receive(phone.changes)

    assert_equal %w[2 2], [OnRecord.order(@records, "zzz").label, OnRecord.order(open(phone), "zzz").label]
    assert_equal "2B", OnRecord.order(@records, "sample-2").label
  end

  def test_a_name_that_is_put_right_is_right_for_that_customer_with_the_sample_and_without_it
    id = take_order(sample_order.customer)
    BakeryParts.keep_customers(@records).call
    edit(id).change_customer(name: "Imogen Vail")
    delete_sample

    assert_equal ["Imogen Vail"], @records.customers.all.map(&:name)
  end
end
