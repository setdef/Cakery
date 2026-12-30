# frozen_string_literal: true

# What an order says of allergies, and that no cake is baked or goes out of the door before somebody has settled them.
require "minitest/autorun"
require_relative "order_parts"
require_relative "customer_parts"
require_relative "fake_history"
require_relative "written_down"
require_relative "on_record"
require_relative "bakery_parts"
require_relative "../lib/main/core"

class AllergyTest < Minitest::Test
  include WrittenDown

  def setup
    @records = Bakery::Sample.records(Date.new(2027, 3, 1), clock: FakeClock.new(Time.new(2027, 3, 1, 9)))
    @history = FakeHistory.new
  end

  # The sample has cakes in the oven, which holds three.
  def room = BakeryParts.set_up(@records, history: @history).set_number(:oven_room, 20)
  def edit(id) = OrderParts::OneOrder.new(@records, id, history: @history)
  def take(**) = edit(OrderParts.take(@records, history: @history).call(customer: Bakery::Customer.new(name: "Ansel Birch"), **))
  def allergies(edit) = OrderParts.page(edit).facts["Customer"]["Allergies"]
  # What somebody hears as they move an order on, or nil once it has gone on.
  def asked(edit)
    controller, question = OrderParts.moving_on(edit)
    controller.advance
    question
  end

  def test_silence_is_not_taken_for_no_allergies
    room
    order = take

    assert_equal "Nobody has asked", allergies(order)
    assert_equal ["Does Ansel Birch Have Any Allergies?", { settled: "None, Go On" }, true], asked(order).then { |one| [one.title, one.choices, one.grave] }
    assert_raises(RuntimeError) { order.advance }
    order.say_allergy_free(true)

    assert_equal ["None", nil], [allergies(order), asked(order).title]

    assert_equal Bakery::Stage::BAKING, order.order.stage
  end

  def test_nothing_goes_on_while_a_question_is_open
    room
    order = take
    order.change_customer(allergies: ["Milk"])
    controller, question = OrderParts.moving_on(order)
    controller.advance

    assert_equal [Bakery::Stage::ORDERED, true], [order.order.stage, question.grave]
    controller.answer(:settled)

    assert_equal [Bakery::Stage::BAKING, nil], [order.order.stage, question.title]
  end

  def test_whoever_answers_on_the_way_to_the_oven_has_asked
    room
    order = take
    order.advance(settled: true)

    assert_equal [Bakery::Stage::BAKING, true], [order.order.stage, order.order.asked?]
    @history.undo

    assert_equal [Bakery::Stage::ORDERED, false], [order.order.stage, order.order.asked?]
  end

  def test_a_cake_with_what_its_customer_is_allergic_to_waits_until_somebody_settles_it
    room
    order = take
    order.change_customer(allergies: ["Milk"])

    assert_equal "Is This Cake Safe for Ansel Birch?", asked(order).title
    assert_raises(RuntimeError) { order.advance }
    order.advance(settled: true)
    2.times { order.advance }

    assert_empty order.to_settle, "it is the same cake, so nobody has to ask again as it goes out of the door"
    order.advance

    assert_equal Bakery::Stage::HANDED_OVER, order.order.stage
  end

  def test_what_was_settled_says_nothing_of_another_cake
    room
    order = take
    order.change_customer(allergies: ["Milk"])
    order.advance(settled: true)
    order.change_cake(flavors: ["Lemon"])

    refute_empty order.to_settle
    @history.undo

    assert_equal Bakery::Stage::BAKING, order.order.stage
  end

  def test_an_ingredient_that_contains_something_else_now_has_to_be_settled_anew
    room
    order = take
    order.change_customer(allergies: %w[Milk Peanuts])
    order.advance(settled: true)
    2.times { order.advance }

    assert_empty order.to_settle
    write_ingredient(@records, @history, "flour", contains: %w[Wheat Peanuts])

    refute_empty order.to_settle, "the new flour says that it can contain peanuts"
  end

  # The card of another customer of the same name can get what was said of this one, and the other way round.
  def test_an_allergy_that_goes_from_what_is_known_of_the_customer_stays_with_their_order
    order = take
    order.change_customer(allergies: ["Milk"])
    CustomerParts.put_right(@records, order.order.customer.id, history: @history, allergies: [])

    assert_equal ["Milk"], order.order.allergies
  end

  def test_an_allergy_that_a_customer_tells_of_later_counts_for_every_order_of_theirs
    order = take(allergy_free: true)
    CustomerParts.put_right(@records, order.order.customer.id, history: @history, allergies: ["Milk"])

    assert_equal [["Milk"], false], [order.order.allergies, order.order.safe?]
  end

  def test_another_customer_has_yet_to_be_asked
    order = take(allergy_free: true)
    order.change(customer: @records.customers.all.find { |one| one.name == "Tobias Marsh" })

    refute_predicate order.order, :asked?
  end

  def test_an_order_that_somebody_fills_in_says_what_they_were_told
    draft = OrderParts.draft(@records, history: @history)
    draft.change_customer(name: "Bea Stone")
    draft.say_allergy_free(true)

    assert_predicate OnRecord.order(@records, draft.write_down), :asked?
    again = OrderParts.draft(@records, history: @history)
    again.change_customer(name: "Cleo Stone", allergies: ["Milk"])
    again.say_allergy_free(true)

    assert_equal [], again.order.allergies
    assert_equal [true, []], OnRecord.order(@records, again.write_down).then { |order| [order.allergy_free, order.allergies] }
  end

  # A later version of the app can have another form for it. Whatever this one can't read settles nothing.
  def test_what_was_settled_comes_back_from_the_book_as_it_was
    settled = Bakery::Settlement.for(["Milk"], Bakery::Cake.new)

    assert_equal settled, Bakery::Settlement.of(settled.to_field)
    assert_nil Bakery::Settlement.of("everything")
    assert_nil Bakery::Settlement.of({ "allergies" => "Milk", "contains" => [] })
  end

  def test_nothing_of_it_stays_once_the_customer_is_forgotten
    %w[allergies allergy_free settled].each { |field| refute Bakery::Forgetting.impersonal?("order", field, [field]) }
  end
end
