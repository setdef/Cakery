# frozen_string_literal: true

# What somebody does at the bakery, with no screen.
require "minitest/autorun"
require "open3"
require "rbconfig"
require_relative "order_parts"
require_relative "recipe_parts"
require_relative "on_record"
require_relative "customer_parts"
require_relative "pantry_parts"
require_relative "fake_history"
require_relative "worded"
require_relative "bakery_parts"
require_relative "../lib/main/core"

class UseCasesTest < Minitest::Test
  include Worded

  DATE = Date.new(2027, 3, 1)

  def setup
    @clock = FakeClock.new(Time.new(2027, 3, 1, 9))
    @records = Bakery::Sample.records(DATE, clock: @clock)
    @history = FakeHistory.new
  end

  def wait(minutes)
    @clock.pass(minutes)
    OrderParts.oven(@records, history: @history).look
  end

  def order(customer) = @records.orders.all.find { |order| order.customer.name == customer }
  def edit(customer) = OrderParts::OneOrder.new(@records, order(customer).number, history: @history)

  def test_a_search_has_what_is_to_come_first_and_then_what_was_latest_first
    book = OrderParts.find(@records, part: "All Orders")
    all = book.orders
    wait(2 * 24 * 60)
    ahead, before = all.partition { |order| order.date >= @records.clock.today }

    assert_equal [ahead + before.reverse, all.size], book.upcoming_first(all.size)
    assert_equal [ahead.first(2), all.size], book.upcoming_first(2)
    refute_empty before
  end

  def test_a_new_order_is_for_the_first_day_with_room
    number = OrderParts.take(@records, history: @history).call(customer: Bakery::Customer.new(name: "Ansel Birch"), allergy_free: true)

    assert_equal Time.new(2027, 3, 3, 12), OnRecord.order(@records, number).pickup
    @history.undo

    refute OnRecord.stands?(@records, number)
    @history.undo

    assert_equal "Ansel Birch", OnRecord.order(@records, number).customer.name
  end

  def test_undoing_a_change_leaves_what_else_happened
    editor = edit("Tobias Marsh")
    editor.change(notes: "Call first")
    OrderParts::OneOrder.new(@records, editor.number, history: FakeHistory.new).advance
    @history.undo

    assert_equal ["", Bakery::Stage::BAKING], [editor.order.notes, editor.order.stage]
    @history.undo

    assert_equal "Call first", editor.order.notes
  end

  def test_an_order_of_the_sample_has_a_picture
    assert edit("Imogen Vale").photo.start_with?("\x89PNG".b)
  end

  def test_the_same_again_is_no_change
    edit("Tobias Marsh").change(rush: true)

    assert_empty @history.acts
  end

  def test_canceling_an_order_can_be_undone
    editor = edit("Tobias Marsh")
    before = editor.order
    editor.cancel

    refute_predicate editor, :stands?
    @history.undo

    assert_equal before, editor.order
  end

  def test_a_day_that_is_full_says_so
    editor = edit("Marisol Quill")

    assert_equal ["Tue, Mar 2 is full."], warnings_of(editor)
    editor.change_cake(tiers: 5)

    assert_equal ["Tue, Mar 2 is over its 12 tiers by 1."], warnings_of(editor)
  end

  def test_an_order_warns_of_what_the_customer_is_allergic_to
    editor = edit("Casper Dune")

    assert_empty warnings_of(editor)
    editor.change_cake(flavors: ["Carrot"])

    assert_equal ["Casper Dune is allergic to tree nuts, which this cake contains."], warnings_of(editor)
  end

  def test_an_order_says_why_it_can_go_no_further
    editor = edit("Percival Oakes")

    assert_nil hindrance_of(editor)
    editor.advance

    assert_equal "It was handed over.", hindrance_of(editor)
    oven = OrderParts.oven(@records, history: @history)
    3.times { oven.put_next_in }

    assert_equal "The oven is full.", hindrance_of(edit("Beatrix Holloway"))
  end

  def test_orders_are_found_by_part_text_and_rule
    find = OrderParts.find(@records)

    assert_equal 11, find.orders.size
    assert_equal 4, find.counts.fetch("Today")
    find.text = "lemon"

    assert_equal ["Imogen Vale", "Imogen Vale", "Lucian Thorn"], find.orders.map { |order| order.customer.name }
    find.rule = Bakery::Rule.on("tiers", "at least", 4)

    assert_equal ["Lucian Thorn"], find.orders.map { |order| order.customer.name }
    find.text = ""
    find.rule = Bakery::Rule.all([Bakery::Rule.on("price", "at most", 100), Bakery::Rule.any([Bakery::Rule.on("customer", "contains", "MARSH"), Bakery::Rule.on("stage", "is", "Ready")])])

    assert_equal ["Percival Oakes", "Tobias Marsh"], find.orders.map { |order| order.customer.name }
    find.rule = Bakery::Rule.on("flavors", "has all of", %w[Lemon Almond])

    assert_equal ["Lucian Thorn"], find.orders.map { |order| order.customer.name }
    find.rule = nil
    find.part = "Today"
    find.in_order_of("price", descending: true)

    assert_equal "Odalys Finch", find.orders.first.customer.name
  end

  def test_an_order_is_found_by_its_number_and_by_no_part_of_it
    find = OrderParts.find(@records, part: "All Orders")
    shapes = -> { OrderParts.fill_in_cake(@records, edit("Imogen Vale")).shapes }
    found = ->(text) { (find.text = text) && find.orders.map(&:label) }

    assert_includes found.call("7"), "7"
    assert_equal [["7"], ["7"]], ["Order 7", "#7"].map(&found)
    refute_includes found.call("1"), "11"
  end

  # The records remember what years of orders come to, and each change has to count there.
  def test_what_is_remembered_of_an_order_changes_with_it
    find = OrderParts.find(@records, part: "All Orders")
    regulars = -> { OrderParts.fill_in(@records, edit("Casper Dune"), customers: @known ||= CustomerParts.known(@records)).known.keys }
    shapes = -> { OrderParts.fill_in_cake(@records, edit("Imogen Vale")).shapes }
    found = ->(text) { (find.text = text) && find.orders.map { |order| order.customer.name } }

    assert_equal [["Casper Dune"], []], [found.call("casper d"), found.call("hexed")]
    assert_includes regulars.call, "Casper Dune, 555-0108"
    edit("Casper Dune").then { |one| one.change_cake(shape: "Hexagon", message: "Hexed") || one.change_customer(phone: "555-0199") }

    assert_equal [["Casper Dune"], []], [found.call("hexed"), found.call("40 and fine")]
    assert_includes regulars.call, "Casper Dune, 555-0199"
    assert_includes shapes.call, "Hexagon"
    edit("Casper Dune").change_cake(shape: "Round")

    assert_equal Bakery::Cake::SHAPES, shapes.call
  end

  def test_undoing_says_what_it_undoes
    editor = edit("Tobias Marsh")
    editor.change_cake(tiers: 3)
    editor.change_customer(phone: "555-0199")
    editor.advance

    assert_equal ["Change of Tiers", "Change of Phone", "Put in Oven"], @history.acts.map(&:first)
  end

  def ticket_of(edit) = OrderParts.ticket(edit).lines
  def dates_in_words(lines)
    shown = Bakery::ViewModels::DatesColumn.new
    Bakery::Presenters::DatesPresenter.new(shown).dates(Bakery::Output::Dates.new(lines:, may_change: true, coming: false))
    shown.lines.map(&:words)
  end

  def test_the_ticket_of_an_order_has_what_the_kitchen_needs
    ticket = ticket_of(edit("Lucian Thorn")).map(&:text)

    ["Order 7: Lucian Thorn", "Cake: 5 tiers, round, Almond and Lemon", "Allergies: Wheat", "Price: $810, paid"].each { |line| assert_includes ticket, line }
    assert_includes ticket_of(edit("Imogen Vale")).map(&:text), "Allergies: None"
  end

  # Whoever decorates has the plan at hand, and not the app.
  def test_the_plan_and_the_ticket_have_the_message_with_its_cake
    order = edit("Tobias Marsh")
    order.change_cake(message: "Sorry Wren", lettering: Bakery::Lettering.of([["Sorry ", {}], ["Wren", { "size" => 2.0 }]], "Sorry Wren"))
    lines = Bakery::House.new(@records, history: @history, presenters: Bakery::Presenters::Mac.new).then { |house| Looking.at(house.plan_sheet).lines }
    decorate = lines.index { |line| line.text.include?("Decorate: Tobias Marsh") }

    [["    Sorry Wren", lines.fetch(decorate + 1)], ["Message: Sorry Wren", ticket_of(order).find(&:cake)]].each do |text, line|
      assert_equal [text, 2.0], [line.text, line.cake.pieces.last.size]
    end
    order.change_cake(message: "")

    assert_nil ticket_of(order).find(&:cake)
  end

  def test_the_plan_goes_from_day_to_day
    house = Bakery::House.new(@records, history: @history, presenters: Bakery::Presenters::Mac.new)
    plan, shown = house.plan
    plan.look

    assert_equal "Mon, Mar 1: 7 tiers of 12", shown.heading
    plan.choose(shown.date + 1)
    plan.look

    assert_equal "Tue, Mar 2: 12 tiers of 12, which is full", shown.heading
    assert_includes Looking.at(house.plan_sheet).lines.map(&:text), "[ ] 11:00 AM  Hand over: Marisol Quill, 4 tiers, Vanilla and Chocolate"
    refute_equal shown.today, shown.date
  end

  def test_the_oven_takes_the_next_cake_that_waits
    oven = OrderParts.oven(@records, history: @history)
    { "Preheat" => nil, "Bake" => 25, "Cool" => nil }.each { |kind, amount| oven.set(kind, amount) }
    oven.put_next_in
    wait(5)

    assert_equal ["Tobias Marsh", 0.2], oven.baking.first.then { |baking| [baking.order.customer.name, baking.batch.progress] }
    wait(20)

    assert_empty oven.baking
  end

  def test_the_oven_takes_any_temperature_and_time_and_leaves_a_part_out
    oven = OrderParts.oven(@records, history: @history)
    oven.set("Preheat", 310)
    oven.set("Bake", 70)
    oven.set("Cool", nil)

    assert_equal [["Preheat", 310], ["Bake", 70]], @records.settings.oven.phases.map { |phase| [phase.kind, phase.amount] }
    oven.set("Cool", 5)

    assert_equal ["Preheat", "Bake", "Cool"], @records.settings.oven.phases.map(&:kind)
    @history.undo

    assert_nil oven.amount("Cool")
  end

  def test_paying_as_a_cake_is_handed_over_is_undone_as_one
    editor = edit("Tobias Marsh")
    3.times { editor.advance }
    before = editor.order
    editor.hand_over_paid

    assert_equal [true, Bakery::Stage::HANDED_OVER], [editor.order.paid, editor.order.stage]
    @history.undo

    assert_equal before, editor.order
    @history.undo

    assert_equal [true, Bakery::Stage::HANDED_OVER], [editor.order.paid, editor.order.stage]
  end

  def test_today_s_work_starts_with_what_is_ready
    work = OrderParts.today(@records)

    assert_equal ["Percival Oakes", "Imogen Vale", "Tobias Marsh", "Odalys Finch"], work.steps.values.flatten.map { |order| order.customer.name }
    assert_equal [Bakery::Stage::READY, Bakery::Stage::DECORATING, Bakery::Stage::ORDERED], work.steps.keys
    edit("Percival Oakes").advance
    edit("Tobias Marsh").advance

    refute_includes work.steps, Bakery::Stage::READY
  end

  def test_a_draft_is_in_the_book_only_once_it_is_written_down
    draft = OrderParts.draft(@records, history: @history)

    refute draft.changed? || draft.complete?
    draft.change_customer(name: "Ansel Birch")
    draft.change_cake(tiers: 5)
    draft.change(pickup: Time.new(2027, 3, 2, 12))

    assert draft.changed? && draft.complete?
    assert_equal ["Tue, Mar 2 is over its 12 tiers by 5."], warnings_of(draft)
    assert_equal 11, @records.orders.all.size
    number = draft.write_down

    assert_equal ["Ansel Birch", 5], OnRecord.order(@records, number).then { |order| [order.customer.name, order.cake.tiers] }
    @history.undo

    refute OnRecord.stands?(@records, number)
  end

  def test_what_a_draft_changes_is_undone_as_one
    before = order("Tobias Marsh")
    draft = OrderParts.draft(@records, history: @history, number: before.number)
    draft.change_cake(message: "I Remembered")
    draft.change(rush: false)

    assert_equal before, order("Tobias Marsh")
    edit("Tobias Marsh").advance
    draft.write_down

    assert_equal ["I Remembered", false, Bakery::Stage::BAKING], order("Tobias Marsh").then { |order| [order.cake.message, order.rush, order.stage] }
    @history.undo

    assert_equal before, order("Tobias Marsh").with(work: before.work)
    refute OrderParts.draft(@records, history: @history, number: before.number).changed?
  end

  def test_a_shelf_that_runs_low_can_be_filled
    pantry = PantryParts.stock(@records, history: @history)
    lemons = -> { @records.shelves.pantry.then { |shelves| [shelves.low?("lemons"), shelves.on_shelf("lemons"), shelves.left("lemons")] } }

    assert lemons.call.first
    pantry.restock("Lemons", 25)

    assert_equal [false, 40, 30], lemons.call
  end

  def test_a_bakery_that_has_just_begun_warns_of_nothing
    records = BakeryParts.empty
    BakeryParts.beginning(records).call
    pantry = PantryParts.stock(records, history: @history)

    assert_empty records.shelves.pantry.low
    OrderParts.take(records, history: @history).call(cake: Bakery::Cake.of("Vanilla"), allergy_free: true)

    assert_equal %w[Flour Sugar Butter Eggs], records.shelves.pantry.low
    pantry.restock("Flour", 50)
    pantry.count("Lemons", 0)

    assert_equal %w[Sugar Butter Eggs Lemons], records.shelves.pantry.low
  end

  def test_a_draft_goes_back_a_step_and_takes_a_deposit
    draft = OrderParts.draft(@records, history: @history)
    draft.change_customer(name: "Ansel Birch")
    before = draft.state
    draft.change_cake(tiers: 5)
    draft.state = before
    draft.settle(30_00)

    assert_equal [1, "$68, $38 owed"], [draft.order.cake.tiers, Bakery::Words.payment(draft.order)]
    assert_equal "$68, $38 owed", Bakery::Words.payment(OnRecord.order(@records, draft.write_down))
  end

  def test_another_name_in_a_draft_leaves_the_customer_that_the_bakery_knows
    imogen = order("Imogen Vale").customer
    draft = OrderParts.draft(@records, history: @history)
    draft.change(customer: imogen)
    draft.change_customer(name: "Ansel Birch")

    assert_equal "", OnRecord.order(@records, draft.write_down).customer.phone
    assert_equal imogen, order("Imogen Vale").customer
  end

  def test_a_customer_who_cancels_usually_owes_the_price_once_the_work_has_begun
    editor = OrderParts::OneOrder.new(@records, OrderParts.take(@records, history: @history).call(allergy_free: true), history: @history)
    before = editor.usual_fee
    editor.advance

    assert_equal [0, editor.order.price], [before, editor.usual_fee]
  end

  def test_an_order_that_was_canceled_is_taken_up_again
    editor = edit("Tobias Marsh")
    before = editor.order
    editor.cancel(fee: 20_00)

    assert_equal ["$20, not paid", "It was canceled."], [Bakery::Words.payment(editor.order), hindrance_of(editor)]
    editor.reinstate

    assert_equal before, editor.order
    @history.undo

    assert_predicate editor.order, :canceled
    refute @records.orders.there?("another")
  end

  def test_what_is_owed_in_words
    editor = edit("Odalys Finch")

    assert_equal "$376, paid", Bakery::Words.payment(editor.order)
    editor.cancel

    assert_equal "$0, $376 to give back", Bakery::Words.payment(editor.order)
  end

  # An order's sheet asks who fits at each letter of a name, and with years of orders, to go through all
  # of them again takes a good part of a tenth of a second on an iPhone.
  def test_the_customers_are_gone_through_once_until_something_changes
    customers = CustomerParts.known(@records)
    before = customers.all

    assert_same before, customers.all
    edit("Casper Dune").change_cake(tiers: 2)
    refute_same before, customers.all
    CustomerParts.put_right(@records, customers.all.first.id, history: @history, name: "Aaron Abel")

    assert_equal "Aaron Abel", customers.all.first.customer.name
  end

  def test_who_has_ordered_here_and_what_is_put_right_on_all_their_orders
    customers = CustomerParts.known(@records)
    imogen = customers.all.find { |known| known.customer.name == "Imogen Vale" }

    assert_equal [9, 2, Time.new(2027, 3, 2, 13)], [customers.all.size, imogen.orders, imogen.latest]
    CustomerParts.put_right(@records, imogen.id, history: @history, name: "Imogen Vail", allergies: ["Milk"])

    assert_equal 2, @records.orders.all.count { |order| order.customer.name == "Imogen Vail" && order.dangers == ["Milk"] }
    @history.undo

    assert_equal imogen, customers.all.find { |known| known.id == imogen.id }
  end

  # Two devices can say something else of a customer. Whoever saves the form has seen what it says, and that counts.
  def test_whoever_saves_a_customer_says_all_that_the_form_has
    book = OnRecord.book(@records)
    imogen = order("Imogen Vale").customer
    written = book.changes.to_a.reverse.find { |change| change.writes.key?(["customer", imogen.id]) }
    @records.receive([Bakery::Change.new(id: "elsewhere-1", at: written.at, act: "Change of Customer", writes: { ["customer", imogen.id] => { "phone" => Bakery::Write.new("555-0199", []) } })])

    refute_empty book.facts.others(["customer", imogen.id], "phone")
    now = @records.customers.find(imogen.id)
    CustomerParts.put_right(@records, imogen.id, history: @history, phone: now.phone)

    assert_empty book.facts.others(["customer", imogen.id], "phone")
  end

  def test_those_who_ordered_before_are_found_by_a_part_of_their_name
    customers = CustomerParts.known(@records)
    imogen = order("Imogen Vale").customer.id

    assert_equal ["Imogen Vale"], customers.fitting(" vale").map { |known| known.customer.name }
    assert_empty customers.fitting("vale", except: imogen) + customers.fitting("")
  end

  def test_the_last_flavor_stays
    stop = RecipeParts.stop(@records, history: @history)
    @records.flavors.all.drop(1).each { |flavor| stop.drop(flavor.id) }

    assert_raises(ArgumentError) { stop.drop(@records.flavors.all.first.id) }
  end

  def test_the_orders_of_years_are_found_by_their_dates
    edit("Tobias Marsh").change(pickup: Time.new(2025, 12, 24, 15))
    dates = OrderParts.dates(@records)

    assert_equal ["2027  (10)", "2025  (1)"], dates_in_words(dates.lines)
    assert_equal ["Mon 1  (3)", "Tue 2  (3)"], dates_in_words(dates.lines([2027, 3]).first(2))
    path = dates.path(order("Tobias Marsh"))

    assert_equal [2025, 12, 24], path.first(3)
    assert_equal ["3:00 PM  Tobias Marsh"], dates_in_words(dates.lines(path.first(3)))
    assert_equal [order("Tobias Marsh"), nil], [dates.order(path), dates.order(path.first(2))]
  end

  def stock = PantryParts.stock(@records, history: @history)

  # What a form for a shelf tells its output.
  AS_IT_IS = PantryParts::Told.new
  def told(entry)
    entry.look
    AS_IT_IS.last
  end

  def test_a_shelf_is_filled_in_as_the_delivery_note_has_it
    entry = Bakery::FillInShelf.new(stock, "Flour", output: AS_IT_IS)

    assert_equal [%w[bags], 45, false], told(entry).then { |one| [one.packages.map(&:several), one.before, one.complete] }
    entry.enter(0, 2)
    entry.enter(1, 1.5)

    assert_equal [45, 146.5, true], told(entry).then { |one| [one.before, one.after, one.complete] }
    entry.write_down

    assert_equal [146.5, 1], [stock.after("Flour", 0), @history.acts.size]
  end

  def test_a_count_can_find_nothing_and_nobody_loses_more_than_there_is
    entry = Bakery::FillInShelf.new(stock, "Eggs", way: :lost, output: AS_IT_IS)
    entry.enter(0, 20)

    assert_equal [179, true, false], told(entry).then { |one| [one.before, one.after.negative?, one.complete] }
    entry.way = :counted
    entry.enter(0, nil)
    entry.enter(1, 0)

    assert told(entry).complete
    entry.write_down

    assert_equal 0, stock.after("Eggs", 0)
  end

  def test_the_orders_that_take_an_ingredient
    output = PantryParts::Told.new
    Bakery::SeeShelf.new(shelves: @records.shelves, orders: @records.orders, output:).look("lemons")

    assert_equal([["Imogen Vale", 6], ["Lucian Thorn", 4]], output.last.takers.map { |taker| [taker.order.customer, taker.amount] })
  end

  # The screens know the use cases, and nothing the other way round.
  def test_none_of_it_knows_of_a_screen
    out, status = Open3.capture2e(RbConfig.ruby, "-e", "require ARGV[0]; Bakery::Sample.records; print defined?(Step.framework).inspect", File.expand_path("../lib/main/core", __dir__))

    assert_predicate status, :success?, out
    assert_equal "nil", out
  end
end
