# frozen_string_literal: true

# What each screen would show, and what each act does, with no screen, no file, and no Step.
# What the view models take and give is held to their signatures meanwhile.
require "minitest/autorun"
require_relative "filled_in"
require_relative "worded"
require_relative "pantry_parts"
require_relative "order_parts"
require_relative "fake_history"
require_relative "fake_notifications"
require_relative "held_to_signatures"
require_relative "on_record"
require_relative "bakery_parts"
require_relative "../lib/main/core"

HeldToSignatures.watch(Bakery::ViewModels)
HeldToSignatures.watch(Bakery::Controllers)

class ViewModelsTest < Minitest::Test
  include Worded

  Shown = Bakery::ViewModels
  # For a bakery that isn't shared.
  PRESENTERS = Bakery::Presenters::Mac.new

  # A picture that is there as soon as somebody has chosen it, as a file is.
  AtOnce = Struct.new(:bytes) do
    def bring = yield(bytes, nil)
    def stop = nil
  end

  def setup
    @clock = FakeClock.new(Time.new(2027, 3, 1, 9))
    @records = Bakery::Sample.records(Date.new(2027, 3, 1), clock: @clock)
    @history = FakeHistory.new
  end

  def run_oven = OrderParts.oven(@records, history: @history)
  def oven = Looking.at(house.oven)
  def order(customer) = @records.orders.all.find { |order| order.customer.name == customer }

  # What stands in the place of an empty list, with the names of what somebody can do there.
  def said(nothing) = [nothing.title, nothing.text, nothing.acts.map { |act| nothing.name(act) }]

  def wait(minutes)
    @clock.pass(minutes)
    run_oven.look
  end

  def row(order) = Bakery::Presenters::OrderRowsPresenter.new.row(Bakery::Telling.order(order))

  def test_an_order_in_a_list_and_as_a_text
    line = row(order("Tobias Marsh"))

    assert_equal ["Tobias Marsh", "Mon, Mar 1 at 2:00 PM", "1 tier, Chocolate", "Ordered", "$85", false, "2:00 PM, rush\n1 tier, Chocolate"], [line.customer, line.pickup, line.cake, line.stage, line.price, line.paid, line.summary]
    assert_equal "Tobias Marsh: 1 tier of Chocolate, Mon, Mar 1 at 2:00 PM, $85", line.as_text
    OrderParts::OneOrder.new(@records, line.id, history: @history).cancel

    assert_equal "Canceled", row(OnRecord.order(@records, line.id)).stage
  end

  def test_the_oven_says_which_cake_is_done_next
    assert_equal [nil, "The oven is empty.", true], [oven.next_out, oven.timer, oven.ready]
    house.oven.first.put_next_in
    wait(20)
    house.oven.first.put_next_in

    assert_equal ["49 min left, Tobias Marsh", "The cake of Tobias Marsh has 49 minutes left", "The Oven at 9:20 AM"], [oven.timer, oven.next_out.spoken, oven.title]
    assert_equal ["Bake for 35 minutes, 49 minutes left", "49 min"], oven.racks.first.then { |rack| [rack.state, rack.left] }
    assert_in_delta 20.0 / 69, oven.racks.first.progress
  end

  def test_the_oven_takes_only_a_cake_that_waits_while_it_has_room
    tobias = order("Tobias Marsh").id

    assert_equal [true, false], [tobias, order("Percival Oakes").id].map { |id| oven.takes.include?(id) }
    house.oven.first.put_in(tobias)

    refute_includes oven.takes, tobias
    2.times { house.oven.first.put_next_in }

    assert_equal [false, [], 3], [oven.ready, oven.takes, oven.racks.size]
    refute_empty oven.waiting
    assert_equal oven.there, [*oven.racks, *oven.waiting].map(&:id)
  end

  def test_each_part_of_the_baking_takes_any_number_or_is_left_out
    controller, shown = house.oven
    controller.look
    dial = ->(place) { shown.dials.fetch(place) }

    assert_equal ["Preheat to", "°F", "350", %w[325 350 375], ["None", "325 °F", "350 °F", "375 °F"], 2], dial.call(0).then { |one| [one.caption, one.unit, one.amount, one.common, one.choices, one.choice] }
    refused = ["55", "0", "a while"].map do |text|
      controller.type(1, text)
      shown.refusal
    end

    assert_equal [nil, "“0” isn’t an amount that the oven can bake by.", "“a while” isn’t an amount that the oven can bake by."], refused
    assert_equal "In minutes, or nothing to leave it out.", dial.call(1).hint
    controller.choose(2, 0)

    assert_equal [["None", "25 min", "35 min", "45 min", "55 min"], 4, "", 0, nil], [dial.call(1).choices, dial.call(1).choice, dial.call(2).amount, dial.call(2).choice, shown.refusal]
    controller.choose(2, 1)

    assert_equal "10", dial.call(2).amount
    controller.type(2, " ")

    assert_equal "", dial.call(2).amount
  end

  def test_a_cake_to_draw
    look = row(order("Tobias Marsh")).look

    assert_equal [1, [6], true, 1, "Sorry I Forgot", "Marker Felt", true, "A round cake with 1 tier of Chocolate, that says Sorry I Forgot"], [look.tiers, look.tier_inches, look.round?, look.piping, look.message, look.font, look.icing.dark?, look.words]
  end

  # An order by its id: how it stands, what somebody asks about it, and what they do with it.
  def now(id) = Looking.at(house.order(id))
  def page(id) = Looking.at(house.order_page(id))
  def at(id) = house.order(id).first
  def advance(id) = house.moving_on(id).tap { |controller, _question| controller.advance }

  def test_what_somebody_at_the_counter_asks_about_an_order
    lucian = page(id("Lucian Thorn"))
    tobias = id("Tobias Marsh")

    assert_equal [{ "Phone" => "555-0106", "Allergies" => "Wheat" }, "5 tiers, round", "Almond and Lemon"], [lucian.facts["Customer"], *lucian.facts["Cake"].values_at("Size", "Flavor")]
    assert_equal "None", page(tobias).facts["Customer"]["Allergies"]
    assert_equal ["Put in Oven", "Bake", "Put in Oven", "Mark as Paid", "Cancel Order"], now(tobias).then { |one| [one.act, one.short_act, one.next_step, one.paid_act, one.cancel_act] }
  end

  def bill(id) = page(id).bill.map { |line| [line.reason, line.amount, line.sum] }

  def test_a_bill_says_what_is_owed_or_to_give_back
    tobias = id("Tobias Marsh")
    money = -> { now(tobias).then { |one| [one.settling, one.gives_back, one.owed, one.owed_words] } }

    assert_equal [["6-inch tier", "$60", false], ["Piping", "$8", false], ["Rush", "$17", false], ["Total", "$85", true], ["Owed", "$85", true]], bill(tobias)
    assert_equal ["Take Payment", false, 85.0, "$85 is owed."], money.call
    at(tobias).settle(100, false)

    assert_equal [["Total", "$85", true], ["Paid", "-$100", true], ["To Give Back", "$15", true]], bill(tobias).last(3)
    assert_equal ["Give Back", true, 15.0, "$15 is to give back."], money.call
    at(tobias).settle(15, true)

    refute now(tobias).open
  end

  def test_an_amount_of_nothing_is_none_and_the_screen_hears_of_it
    controller, tobias = house.order(id("Tobias Marsh"))
    controller.look
    controller.settle(0, false)

    assert_equal ["Enter an amount of more than nothing.", 85.0], [tobias.refusal, now(tobias.id).owed]
    controller.settle(5, false)

    assert_nil tobias.refusal
  end

  # What somebody was asked for is what counts, also when another device took the money meanwhile.
  def test_an_answer_is_for_what_was_asked
    tobias = id("Tobias Marsh")
    back = now(tobias).gives_back
    at(tobias).mark_as_paid(true)
    at(tobias).settle(5, back)

    assert_equal "$5 is to give back.", now(tobias).owed_words
  end

  def test_a_cake_that_somebody_has_yet_to_pay_is_asked_for_as_it_is_handed_over
    tobias = id("Tobias Marsh")
    at(tobias).settle(40.5, false)

    assert_equal [nil] * 3, Array.new(3) { advance(tobias).last.title }
    controller, question = advance(tobias)

    assert_equal ["Tobias Marsh has yet to pay $44.50.", ["Paid, Hand Over", "Hand Over Unpaid"], "Not Now", false], [question.title, question.choices.values, question.leave, question.grave]
    assert_equal "Ready", now(tobias).line.stage
    controller.answer(:paid)

    assert_equal [nil, true, "It was handed over."], [question.title, now(tobias).paid, now(tobias).next_step]
  end

  def test_what_somebody_hears_before_they_cancel
    tobias = id("Tobias Marsh")
    asked = -> { Looking.at(house.cancellation(tobias)) }

    assert_equal ["Cancel the order of Tobias Marsh? They will owe nothing.", 0.0, "Cancel Order"], asked.call.then { |one| [one.question, one.fee, one.done] }
    advance(tobias)

    assert_equal ["Cancel the order of Tobias Marsh? They will owe $85, since the work has begun.", 85.0], asked.call.then { |one| [one.question, one.fee] }
    at(tobias).cancel(20)

    assert_equal [[["Fee", "$20", true], ["Owed", "$20", true]], "Reinstate Order", "It was canceled."], [bill(tobias), now(tobias).cancel_act, now(tobias).next_step]
    assert_equal [20.0, "Change the Fee"], asked.call.then { |one| [one.fee, one.done] }
    at(tobias).cancel(30)

    assert_equal ["Fee", "$30", true], bill(tobias).first
    at(tobias).reinstate

    refute now(tobias).canceled
  end

  def test_an_order_is_marked_as_paid_only_where_that_means_something
    tobias = id("Tobias Marsh")
    at(tobias).cancel

    refute now(tobias).payable
    at(tobias).reinstate
    at(tobias).mark_as_paid(true)

    assert_equal [true, "Mark as Not Paid"], [now(tobias).payable, now(tobias).paid_act]
  end

  def plan(*days) = Looking.at(house.plan, days)
  def choose(date) = house.plan.first.choose(date)

  def test_the_day_that_somebody_chose
    assert_equal ["Mon, Mar 1: 7 tiers of 12", true, "Percival Oakes", "5:00 AM ✓"], [plan.heading, plan.date == plan.today, plan.lines.first.customer, plan.lines.first.begins.fetch("Bake")]
    assert_equal plan.there, plan.lines.map(&:id)
    choose(Date.new(2027, 3, 4))

    assert_equal ["No Orders", "Thu, Mar 4 has room for 12 tiers.", ["New Order for This Day"]], said(plan.nothing)
    assert_equal "Baking 2027-03-04", Looking.at(house.plan_sheet).title
    assert_equal ["Tue 2", "12 tiers", 12, 12, 11, "Tue, Mar 2, 12 tiers of 12, full"], plan(Date.new(2027, 3, 2)).cards.first.then { |day| [day.name, day.tiers, day.ordered, day.room, day.tight_at, day.spoken] }
  end

  def test_an_order_that_is_moved_to_a_day_keeps_its_hour
    choose(Date.new(2027, 3, 4))
    house.plan.first.move(order("Tobias Marsh").id)

    assert_equal ["Thu, Mar 4 at 2:00 PM"], plan.lines.map(&:pickup)
  end

  def test_a_calendar_draws_only_the_marks_that_changed
    marks = house.marks

    assert_equal 5, Looking.at(marks).changed.size
    # Whoever goes from day to day changes nothing, and years of orders have thousands of days.
    @records.settings.define_singleton_method(:working_day) { raise "nothing has changed" }

    assert_empty Looking.at(marks).changed
    @records.settings.singleton_class.remove_method(:working_day)

    assert_equal [:some, :full, nil], [1, 2, 4].map { |day| Looking.at(marks).marks[Date.new(2027, 3, day)] }
    house.plan.first.move(order("Marisol Quill").id, Date.new(2027, 3, 4))

    assert_equal [2, 4], Looking.at(marks).changed.map(&:day).sort
  end

  def test_an_order_for_a_day_is_for_noon_and_for_later_today_once_that_has_gone_by
    assert_equal Time.new(2027, 3, 1, 12), plan.pickup
    wait(4 * 60)

    assert_equal Time.new(2027, 3, 1, 14), plan.pickup
    choose(Date.new(2027, 2, 27))

    assert_equal Time.new(2027, 2, 27, 12), plan.pickup
    draft = OrderParts.draft(@records, history: @history)
    draft.change(pickup: plan.pickup)

    assert_includes cautions(draft.warnings), "Sat, Feb 27 at 12:00 PM has gone by."
  end

  def book(part = "All Orders") = house.book(part)

  def test_the_book_of_orders_by_its_parts_a_text_and_flavors
    orders = Looking.at(book)

    assert_equal ["11 orders, $3,079", 4, true, false], [orders.total, orders.parts["Today"].count, orders.parts.key?("Unpaid"), orders.parts.key?("Oven")]
    controller, search = house.order_search
    controller.look_for("All Orders", " car ", [])

    assert_equal ["Carrot"], search.completing
    controller.look_for("All Orders", "", %w[Almond Lemon])

    assert_equal [["Lucian Thorn"], []], [search.days.values.flatten.map(&:customer), search.completing]
  end

  def test_a_search_by_rules
    controller, orders = book
    large = { fact: "tiers", test: "at least", value: 3 }
    controller.look_by({ all: [large, { fact: "paid", test: "is", value: false }] })

    assert_equal 3, orders.lines.size
    controller.look_by({ any: [large, { fact: "stage", test: "is", value: "Ready" }] })

    assert_includes orders.lines.map(&:customer), "Percival Oakes"
    controller.look_by(nil)

    assert_equal 11, orders.lines.size
  end

  def test_a_search_says_when_it_leaves_some_out_and_which_year_a_day_is_in
    OrderParts::OneOrder.new(@records, order("Tobias Marsh").id, history: @history).change(pickup: Time.new(2025, 3, 1, 14))

    assert_equal [["Mon, Mar 1"], "The first 3 of 11"], Looking.at(house.order_search(most: 3)).then { |found| [found.days.keys, found.note] }
    assert_equal ["Sat, Mar 1, 2025", ""], Looking.at(house.order_search(most: 20)).then { |found| [found.days.keys.last, found.note] }
  end

  def test_what_an_empty_list_says
    controller, orders = book("Canceled")
    controller.look

    assert_equal ["Nobody Has Canceled", "", []], said(orders.nothing)
    controller.look_for("no such cake")

    assert_equal ["No Orders Found", "Nothing here fits what you look for.", ["End Search"]], said(orders.nothing)
    controller.look_for(" ")
    controller.look_in("All Orders")

    assert_nil orders.nothing
    empty = BakeryParts.empty

    assert_equal ["No Orders Yet", "Write down the first one, or set your prices and flavors first.", ["New Order", "Set Up Your Bakery"]], said(Looking.at(house_of(empty).book).nothing)
    assert_equal "No Orders Yet", Looking.at(house_of(empty).today).nothing.title
  end

  def test_what_comes_next_today
    today = Looking.at(house.today)

    assert_equal ["Mon, Mar 1", ["Ready", "To Decorate", "To Bake"], ["Percival Oakes"]], [today.note, today.steps.keys, today.steps["Ready"].map(&:customer)]
    @records.orders.all.each { |one| OrderParts::OneOrder.new(@records, one.id, history: @history).cancel }

    assert_equal "All Done for Today", Looking.at(house.today).nothing.title
  end

  def settings = filled(BakeryParts.settings(@records, history: @history))
  # Sets a number of the settings by its name, and gives it as it is then.
  def set(name, number)
    settings.number(name, number)
    [*settings.work, *settings.prices, settings.rush].find { |one| one.name == name }
  end

  def test_what_staff_set_is_kept_within_what_makes_sense
    tiers, oven, bake, = settings.work

    assert_equal ["Time in a day for", "12 tiers", "3 cakes", "5 hours before the pickup"], [tiers.caption, tiers.words, oven.words, bake.words]
    assert_equal [99, 18, 3], [set(:tiers_a_day, 500), set(:bake, 18), set(:oven_room, nil)].map(&:value)
    assert_equal ["Rush", 25, 0, 200, 5], settings.rush.then { |rush| [rush.caption, rush.value, rush.lowest, rush.highest, rush.step] }
  end

  def test_prices_are_in_dollars_and_never_less_than_nothing
    first = set(:first_tier, 65.5)

    assert_equal ["First tier", 65.5, 65_50, 10_000], [first.caption, first.value, @records.settings.prices.first_tier, first.highest]
    assert_equal 0, set(:first_tier, -5).value
    settings.name = " "

    assert_equal "Bakery", settings.name
  end

  def test_the_top_of_an_order_and_what_comes_next
    tobias = id("Tobias Marsh")

    assert_equal ["Tobias Marsh, Ordered", "Ordered, Mon, Mar 1 at 2:00 PM", "$85, not paid", true], now(tobias).then { |one| [one.heading, one.state, one.payment, one.goes_on] }
    3.times { advance(tobias) }
    advance(tobias).first.answer(:unpaid)

    refute now(tobias).goes_on
    draft = filled(house.draft).order

    assert_equal ["New Order", false], [draft.heading, draft.goes_on]
  end

  def test_what_stands_at_the_parts_of_the_office
    assert_equal ["4 orders", "10:00 AM"], [Looking.at(book).parts["Today"].words, Looking.at(house.next_pickups, 5).lines.first.time]
  end

  def filled(filling) = FilledIn.new(filling)
  def house_of(records) = Bakery::House.new(records, history: @history, presenters: PRESENTERS)
  def house = @house ||= house_of(@records)
  def id(customer) = order(customer).id

  def test_a_form_takes_what_somebody_enters_as_far_as_it_makes_sense
    form = filled(house.form(id("Tobias Marsh")))
    form.tiers = 500

    assert_equal [12, 12, "12 tiers, #{now(id("Tobias Marsh")).line.price}"], [form.tiers, form.most_tiers, form.tiers_and_price]
    form.tiers = 2

    assert_equal ["6, 9", true, false], [form.sizes, form.sizes?("8 and 12"), form.sizes?("large")]
    form.sizes = "large"
    form.sizes = "8 and 12"
    form.shape = "petal"
    form.flavors.choose([])
    form.flavors.toggle("Lemon")
    form.icing = [1.5, 0.0, -1.0]
    form.piping = 0

    assert_equal ["8, 12", "Petal", %w[Chocolate Lemon], [1.0, 0.0, 0.0], "None"], [form.sizes, form.shape, form.flavors.chosen, [form.icing.red, form.icing.green, form.icing.blue], form.piping_in_words]
    assert_includes form.shapes, "Petal"
  end

  def test_a_form_has_who_wants_the_cake_and_what_it_costs
    tobias = id("Tobias Marsh")
    form = filled(house.form(tobias))
    form.name = "Tobias  "
    form.message = " Sorry\n"

    assert_equal %w[Tobias Sorry], [form.name, form.message]
    form.enter_name("Imogen Vale, 555-0101")

    assert_equal ["Imogen Vale", "555-0101"], [form.name, form.phone]
    form.enter_name("Vale")

    assert_includes form.fitting.customers.map(&:label), "Imogen Vale, 555-0101, 2 orders"
    form.allergies.choose(house.form(tobias).last.fetch(:allergies).then { |names| Looking.at(names, ["dairy, kiwi"]) }.standing)
    form.allergies.add("milk and plums")
    form.discount = "$5.50"
    form.discount = "a little"

    assert_equal [%w[Milk Kiwi Plums], "5.5", "Rush order, 25% more"], [form.allergies.chosen, form.discount, form.rush_in_words]
    form.discount = ""

    assert_equal "0", form.discount
    form.bring_photo(AtOnce.new("picture"))

    assert_equal ["picture", true], [form.part(:photo).bytes, form.photo]
    house.order(tobias).first.cancel
    form.fee = "20"

    assert_equal ["20", "$20, not paid", false], [form.fee, form.order.payment, form.editable]
  end

  # The Mac's app makes a window for a new order ahead, whoever has it.
  def test_a_draft_says_why_somebody_who_may_only_look_can_not_take_it
    draft = filled(house.draft)

    assert_nil draft.order.hindrance
    @records.instance_variable_get(:@book).may_change = false

    assert_equal "You can look at this bakery, and not change it.", draft.order.hindrance
  end

  # A screen has these open while the owner of the bakery takes the right away on another device.
  def test_what_is_open_hears_that_somebody_may_only_look_now
    form = filled(house.form(id("Tobias Marsh")))
    draft = filled(house.draft)
    showpiece = filled(house.showpiece)

    assert_equal [true, true, true, true], [form.editable, form.order.may_change, draft.editable, showpiece.editable]
    @records.instance_variable_get(:@book).may_change = false
    @records.read_again

    assert_equal [false, false, false, false], [form.editable, form.order.may_change, draft.editable, showpiece.editable]
  end

  # A photo that is on its way changes nothing of the order before it is there.
  def test_a_draft_says_that_it_waits_for_a_photo_and_a_form_why_none_came
    draft = filled(house.draft)
    draft.name = "Ansel Birch"

    assert_equal ["", nil], [draft.lacks, draft.part(:photo).trouble]
    late = Object.new
    def late.bring(&heard) = @heard = heard
    def late.stop = nil
    def late.fail(why) = @heard.call(nil, why)
    draft.bring_photo(late)

    assert_equal ["Waiting for the photo", false], [draft.lacks, draft.complete]
    late.fail(:not_a_picture)

    assert_equal ["", "The photo couldn’t be added. It isn’t a picture that the bakery can read."], [draft.lacks, draft.part(:photo).trouble]
  end

  def test_a_draft_says_what_it_lacks_and_what_somebody_would_lose
    steps = FakeHistory.new
    draft = filled(house.draft(steps:, like: id("Imogen Vale"), pickup: Time.new(2027, 3, 4, 12)))

    assert_equal ["New Order", "", 2, false, "Needs a name"], [draft.title, draft.message, draft.tiers, draft.changed, draft.lacks]
    heard = 0
    draft.watch { heard += 1 }
    draft.name = "Ansel Birch"
    draft.tiers = 3

    assert_equal [true, "", "Discard Order", 2, ["Change of Name", "Change of Tiers"]], [draft.changed, draft.lacks, draft.discard, heard, steps.acts.map(&:first)]
    steps.undo

    assert_equal [2, "Ansel Birch"], [draft.tiers, draft.name]
    assert_equal "Ansel Birch", now(draft.write_down).customer
    assert_equal "Discard your changes?", filled(house.draft(id("Tobias Marsh"))).question
  end

  def test_an_ingredient_is_written_down_once_it_says_enough
    form = filled(house.ingredient)

    assert_equal ["New Ingredient", "Add to Pantry", "It needs a name."], [form.title, form.done, form.trouble]
    form.name = "Pistachios"
    form.unit = "lb"
    form.place = " Storeroom , Top Shelf"
    form.room = "plenty"

    assert_equal ["plenty", "“plenty” isn’t a number."], [form.room, form.trouble]
    form.room = "25"

    assert_equal ["Say what a package is called, and how much it holds.", "“2 cups” isn’t a number.", nil], [{ one: "bag" }, { one: "bag", holds: "2 cups" }, { one: "bag", holds: "40 oz" }].map { |package| form.put_package(**package) }
    form.packages = [*form.packages.map(&:to_h), { one: "box" }]

    assert_equal "Say what a package is called, and how much it holds.", form.trouble
    form.remove_package(1)
    form.harmless = true
    form.contains.toggle("Tree Nuts")

    refute form.harmless
    form.harmless = true

    assert_empty form.contains.chosen
    form.contains.toggle("Tree Nuts")
    again = filled(house.ingredient(form.write_down))

    assert_equal ["Storeroom, Top Shelf", ["bag", "bags", "2.5"], ["Tree Nuts"], true], [again.place, again.packages.first.to_h.values, again.contains.chosen, again.droppable]
    refute filled(house.ingredient("flour")).droppable
  end

  def test_a_recipe_takes_lines_for_what_the_pantry_lacks
    form = filled(house.recipe(name: "Pistachio"))
    form.take("Sugar", "0.5")

    assert_nil form.add_line(name: "cocoa butter", amount: "1.5", unit: "lb")
    form.take("Sugar", "12 oz")

    assert_equal [2, "0.75", "Cocoa butter will be new in the pantry.", nil], [form.lines.size, form.lines.first.amount, form.news, form.trouble]
    assert_equal ["Say how much Eggs a tier takes.", "Say which ingredient that is.", "“some” isn’t a number."], [["Eggs", ""], ["", "2"], ["Eggs", "some"]].map { |name, amount| form.add_line(name:, amount:) }
    form.take("Sugar", "some")

    assert_equal ["some", "“some” isn’t a number."], [form.lines.first.amount, form.trouble]
    form.take("Sugar", "0.75")
    form.steps = "Grind\n\n Fold "
    id = form.write_down

    assert_equal ["Grind\nFold", "0.75 lb Sugar, 1.5 lb Cocoa butter"], [filled(house.recipe(id)).steps, Looking.at(house.recipes).flavors.find { |line| line.id == id }.takes]
    assert_includes filled(house.recipe("lemon")).brought, "Milk"
  end

  def test_the_lines_of_a_recipe_are_read_together
    form = filled(house.recipe(name: "Pistachio"))
    form.lines = [{ name: "Flour", amount: "8 oz" }, { name: "Pistachio Paste", amount: "4 oz" }, { name: "", amount: "" }]
    form.inches = "9"

    assert_equal [%w[lb oz], [false, true, false], ["0.5", "4"], "9", nil], [form.lines.first(2).map(&:unit), form.lines.map(&:fresh), form.lines.first(2).map(&:amount), form.inches, form.trouble]
    form.lines = [{ name: "Flour", amount: "x" }]

    assert_equal "“x” isn’t a number.", form.trouble
  end

  def test_who_has_ordered_here_is_put_right_and_can_be_forgotten
    imogen = BakeryParts.forgetting(house, id("Imogen Vale")).customer
    form = filled(house.customer_form(imogen))
    form.name = "Imogen Vail"
    form.write_down
    line = Looking.at(house.customers).rows.find { |one| one.id == imogen }

    assert_equal ["Imogen Vail", "2", "Tue, Mar 2"], [line.name, line.orders, line.latest]
    assert_equal ["Forget Imogen Vail?", false], Looking.at(house.forgetting, imogen).then { |shown| [shown.question.title, shown.possible] }, "nothing is kept that they could go from"
  end

  def test_the_showpieces_and_the_orders_of_years
    first = Looking.at(house.showpieces).cakes.first

    assert_equal [first, "#{first.name}, #{Bakery::Words.tiers(first.look.tiers)}"], [Looking.at(house.showpieces).cakes.first, first.words]
    form = filled(house.showpiece(like: id("Tobias Marsh")))

    assert_equal ["New Showpiece", "", "It needs a name."], [form.title, form.message, form.trouble]
    assert_equal ["2027", 3], [Looking.at(house.dates).lines.first.words[0, 4], Looking.at(house.dates, [2027]).lines.first.step]
    assert_includes Looking.at(house.dates, [2027, 3, 1]).lines.map(&:order), id("Percival Oakes")
    assert_nil Looking.at(house.dates, [2027]).lines.first.order
  end

  # A bakery that lost its beginnings with a damaged part of its file.
  def test_every_empty_list_says_what_to_do_first
    empty = Bakery::House.new(BakeryParts.empty, history: @history, presenters: Bakery::Presenters::Mac.new)

    assert_equal ["The Shelves Are Empty", ["New Ingredient", "Put Back"]], said(Looking.at(empty.pantry).nothing).values_at(0, 2)
    assert_equal ["Nothing to Bake", ["New Flavor", "Put Back"]], said(Looking.at(empty.recipes).nothing).values_at(0, 2)
    assert_equal ["No Customers Yet", ["New Order"]], said(Looking.at(empty.customers).nothing).values_at(0, 2)
    assert_equal ["No Showpieces Yet", ["New Showpiece"]], said(Looking.at(empty.showpieces).nothing).values_at(0, 2)
    assert_equal [["The Oven Is Empty", "", []], ["No Cake Waits", "", []]], Looking.at(empty.oven).then { |oven| [oven.empty, oven.none_waits] }.map { |nothing| said(nothing) }
    assert_equal "Drag a cake here, or put the next one in.", oven.empty.text
    empty.at_work.first.put_back_beginnings

    assert_equal [9, 5], [Looking.at(empty.pantry).shelves.size, Looking.at(empty.recipes).flavors.size]
  end

  def test_nobody_begins_a_cake_without_a_flavor_but_for_one_like_another
    assert_nil BakeryParts.missing(house)
    showpiece = Looking.at(house.showpieces).cakes.first
    drop_every_flavor
    missing = BakeryParts.missing(house)

    assert_equal ["A Cake Needs a Flavor", ["New Flavor", "Put Back"]], said(missing).values_at(0, 2)
    assert_equal [nil, nil], [BakeryParts.missing(house, showpiece: showpiece.id), BakeryParts.missing(house, like: id("Imogen Vale"))]
    assert_equal showpiece.look.tiers, filled(house.draft(showpiece: showpiece.id)).look.tiers
    assert_equal %w[Vanilla Lemon], filled(house.draft(like: id("Imogen Vale"))).flavors.chosen
    house.at_work.first.put_back_beginnings

    assert_equal [nil, 1], [BakeryParts.missing(house), filled(house.draft).flavors.chosen.size]
  end

  # Stands as a bakery that is on its way from iCloud, until a test says that it is here.
  class OnItsWay
    attr_reader :standing

    def initialize = stand(true)
    def stand(to_come) = @standing = Bakery::Sharing::Standing.new(kind: to_come ? :arriving : :shared, waiting: 0, stuck: 0, orders: 0, to_come:)
    def watch(&heard) = @heard = heard

    def arrive
      stand(false)
      @heard.call(standing)
    end
  end

  def test_nobody_adds_what_is_on_its_way_and_an_empty_place_says_so_until_it_is_here
    empty = BakeryParts.empty
    share = BakeryParts.share(empty, sharing = OnItsWay.new)
    bakery = Bakery::House.new(empty, history: @history, share:, presenters: Bakery::Presenters::Mac.new)
    places = -> { [*%i[recipes pantry showpieces customers dates plan].map { |list| Looking.at(bakery.public_send(list)) }, Looking.at(bakery.book("Today")), Looking.at(bakery.order_search)].map(&:nothing) }
    heard = []
    bakery.watch { |what| heard << what }

    assert_equal [["On Its Way from iCloud", "This comes with the rest of the bakery.", []]], places.call.map { |one| said(one) }.uniq
    assert_equal ["A Cake Needs a Flavor", "The flavors are on their way from iCloud, with the rest of the bakery. Try again once they are here.", []], said(BakeryParts.missing(bakery))
    refute Looking.at(bakery.recipes).addable
    sharing.arrive

    assert_equal [%i[orders pantry], true], [heard, Looking.at(bakery.recipes).addable]
    assert_equal ["New Flavor", "Put Back"], said(BakeryParts.missing(bakery)).last
    refute_includes places.call.map(&:title), "On Its Way from iCloud"
  end

  # As a damaged part of the file can have taken them.
  def drop_every_flavor = @records.write("Drop Flavor", @records.flavors.all.to_h { |flavor| [["flavor", flavor.id], { "here" => nil }] })

  def test_a_day_is_done_while_a_cake_waits_for_a_later_one
    @records.orders.all.each { |one| OrderParts::OneOrder.new(@records, one.id, history: @history).cancel }
    OrderParts.take(@records, history: @history).call(pickup: Time.new(2027, 3, 2, 12), allergy_free: true)

    assert_equal [{}, "All Done for Today", "Nobody comes for another cake today."], Looking.at(house.today).then { |today| [today.steps, *said(today.nothing).first(2)] }
  end

  def test_a_form_has_all_of_an_order
    form = filled(house.form(id("Tobias Marsh")))
    form.name = "Vale"
    regular = form.fitting.customers.first
    form.choose_customer(regular.id)
    form.phone = " 555-0142 "
    form.pickup = Time.new(2027, 3, 3, 10, 10)
    form.notes = "Call first"
    form.rush = false
    form.paid = true
    form.font = "Marker Felt"

    assert_equal [regular.name, "555-0142", Time.new(2027, 3, 3, 10, 10), "Call first", false, true], [form.name, form.phone, form.pickup, form.notes, form.rush, form.paid]
    assert_equal ["Marker Felt", true, 5, "1 of 5, $68"], [form.font, form.fonts.include?("Marker Felt"), form.most_piping, form.piping_and_price]
    assert_includes form.regulars.names, "Imogen Vale, 555-0142"
    assert_equal [1, [true, false]], [form.look.tiers, ["6", "x"].map { |text| form.sizes?(text) }]
    form.bring_photo(AtOnce.new("picture"))
    form.remove_photo

    refute form.photo
  end

  def test_a_draft_warns_and_is_for_somebody
    draft = filled(house.draft(customer: BakeryParts.forgetting(house, id("Lucian Thorn")).customer))

    assert_equal [true, true], [draft.customer == BakeryParts.forgetting(house, id("Lucian Thorn")).customer, draft.complete]
    assert_match(/isn’t|don’t take it/, draft.about_losing)
    draft.flavors.choose(["Vanilla"])

    assert_match(/\ALucian Thorn is allergic to wheat/, draft.warnings.first)
    draft.add_flavor("lemon")

    assert_equal %w[Vanilla Lemon], draft.flavors.chosen
  end

  def test_a_customer_is_put_right_and_is_forgotten
    kept = []
    keeper = Object.new.tap { |one| one.define_singleton_method(:forget) { |act, _customer, _orders| kept << act } }
    bakery = Bakery::House.new(@records, history: @history, keeper:, presenters: Bakery::Presenters::Mac.new)
    lucian = BakeryParts.forgetting(bakery, id("Lucian Thorn")).customer
    form = filled(bakery.customer_form(lucian))
    form.phone = "555-0142"
    form.allergies.choose(["Milk"])

    assert_equal ["Lucian Thorn", true], [form.name, form.complete]
    form.write_down
    line = Looking.at(bakery.customers).rows.find { |one| one.id == lucian }

    assert_equal ["555-0142", "Milk", "Milk"], [line.phone, line.allergies, Looking.at(bakery.customers, "", lucian).card.facts["Allergies"]]
    assert_equal [true, true], [Looking.at(bakery.forgetting, lucian), BakeryParts.forgetting(bakery, id("Lucian Thorn"))].map(&:possible)
    bakery.forgetting.first.forget(lucian)

    assert_empty kept, "their cake is still to come"
    assert_equal ["Lucian Thorn Has a Cake to Come", true], Looking.at(bakery.forgetting, lucian).waits.then { |notice| [notice.title, notice.text.include?("Tue, Mar 2 at 3:00 PM")] }
    bakery.order(id("Lucian Thorn")).first.cancel

    assert_nil Looking.at(bakery.forgetting, lucian).waits
    bakery.forgetting.first.forget(lucian)

    assert_equal [["Forget Customer"], []], [kept, @history.acts]
  end

  def test_a_flavor_and_an_ingredient_are_changed_where_each_change_counts_at_once
    form = filled(house.recipe("lemon"))
    form.name = " "

    assert_equal "It needs a name.", form.trouble
    form.name = "Meyer Lemon"
    form.write_down

    assert_equal ["Edit Flavor", "Save", "Meyer Lemon", false], [form.title, form.done, Looking.at(house.recipes, "lemon").card.title, form.new]
    assert_match(/, from the ingredients\.\z/, form.known_contents)
    assert_includes form.ingredients, "Flour"
    assert Looking.at(house.recipes, "lemon").droppable
    house.recipes.first.drop("lemon")

    assert_nil Looking.at(house.recipes, "lemon").card
    fresh = filled(house.ingredient)
    fresh.name = "Pistachios"
    fresh.write_down.then { |id| house.ingredient(id).first.drop }

    refute_includes Looking.at(house.pantry).shelves.map(&:name), "Pistachios"
  end

  def test_customers_are_found_by_a_name_a_phone_or_an_allergy
    assert_equal [["Lucian Thorn"]] * 4, ["lucian", " thorn ", "555-0106", "5550106"].map { |text| Looking.at(house.customers, text).rows.map(&:name) }
    assert_includes Looking.at(house.customers, "wheat").rows.map(&:name), "Lucian Thorn"
    assert_equal [@records.customers.all.size, []], [Looking.at(house.customers).rows.size, Looking.at(house.customers, "nobody").rows.to_a]
  end

  def test_the_orders_of_a_customer_are_there_with_the_latest_first
    lucian = BakeryParts.forgetting(house, id("Lucian Thorn")).customer
    later = filled(house.draft(customer: lucian, pickup: Time.new(2027, 4, 1, 9))).write_down

    assert_equal [later, id("Lucian Thorn")], Looking.at(house.customer, lucian).orders.map(&:id)
    assert_equal ["Lucian Thorn", { "Phone" => "555-0106", "Allergies" => "Wheat" }], Looking.at(house.customer, lucian).to_a.first(2)
    assert_nil Looking.at(house.customer, "nobody").name
  end

  def test_a_form_knows_whether_somebody_would_lose_something_with_it
    customer = filled(house.customer_form(BakeryParts.forgetting(house, id("Lucian Thorn")).customer))
    showpiece = filled(house.showpiece)

    assert_equal [["Edit Customer", false], ["New Showpiece", false]], [customer, showpiece].map { |form| [form.title, form.changed] }
    customer.phone = "555"
    showpiece.name = "Harvest Moon"

    assert_equal [["Discard your changes?", "Discard Changes"], ["Discard this showpiece?", "Discard Showpiece"]], [customer, showpiece].map { |form| [form.question, form.discard] }
    assert_equal [[true, true]] * 2, [customer, showpiece].map { |form| [form.changed, form.complete] }
    refute filled(house.showpiece).tap { |form| form.tiers = 3 }.complete
  end

  def test_a_showpiece_is_added_and_taken_away
    form = filled(house.showpiece)
    form.name = "Harvest Moon"
    id = form.write_down

    assert_equal ["Harvest Moon", "Add Showpiece"], [Looking.at(house.showpieces, id).card.title, form.done]
    house.showpieces.first.drop(id)

    assert_nil Looking.at(house.showpieces, id).card
  end

  def test_the_sample_goes_and_the_orders_are_in_the_order_that_somebody_asks_for
    controller, book = house.book("All Orders")
    controller.sort_by("customer", descending: true)

    assert_equal ["Willa Pemberton", "Customer, message, flavor, or number"], [book.lines.first.customer, book.hint]
    refute_nil book.lines.place_of(id("Tobias Marsh"))
    assert_includes book.sorts, "price"
    assert_equal %w[Ordered Baking Decorating Ready], book.stages.first(4)
    house.settings.first.delete_sample
    controller.look

    assert_empty book.lines
  end

  def test_the_plan_of_a_day_and_who_takes_from_a_shelf
    assert_equal ["Bake", "Decorate", "Hand over"], plan.tasks
    assert_includes plan.there, id("Tobias Marsh")
    assert_match(/\ABaking for Mon, Mar 1$/, Looking.at(house.plan_sheet).text)
    assert_equal ["Imogen Vale", "6"], Looking.at(house.shelf, "lemons").takers.first.then { |line| [line.customer, line.amount] }
    shelf = Looking.at(house.pantry).shelves.find { |one| one.name == "Lemons" }

    assert_equal [true, "#{(shelf.level * 100).round} percent full after the orders"], [shelf.nothing_at < shelf.low_at, shelf.fullness]
  end

  def test_which_order_a_change_was_about
    filled(house.form(id("Tobias Marsh"))).notes = "Call first"

    assert_equal id("Tobias Marsh"), Looking.at(house.at_work).changed_order
  end

  # Stands as a test says.
  class FakeSharing
    def standing = Bakery::Sharing::Standing.new(kind: :removed, waiting: 0, stuck: 0, orders: 0)
    def shared? = true
  end

  # What somebody chooses to hear of on this device, whom the system asks once.
  def test_what_somebody_hears_of_while_the_app_is_closed
    reminders = filled(Bakery::Around.reminders(Bakery::RemindStaff.new(FakeNotifications.new(-> { Time.now }), Bakery::Presenters::ElsewherePresenter.new)))
    changes = 0
    reminders.when_changed { changes += 1 }

    assert_equal [false, false, 1.0, true, nil], [reminders.cakes, reminders.pickups, reminders.ahead.value, reminders.possible, reminders.why_not]
    reminders.cakes = true
    reminders.pickups = true
    reminders.ahead = 1.5
    reminders.ahead = nil

    assert_equal [true, true, 1.5, 3], [reminders.cakes, reminders.pickups, reminders.ahead.value, changes]
  end

  def test_whoever_hears_of_nothing_is_told_why
    refusing = FakeNotifications.new(-> { Time.now }).tap { |system| system.says = :refused }
    refused = filled(Bakery::Around.reminders(Bakery::RemindStaff.new(refusing, Bakery::Presenters::ElsewherePresenter.new)))
    refused.cakes = true

    assert_equal [false, true], [refused.cakes, refused.refused]
    assert_match(/are off in the settings of this device/, refused.why_not)
    without = Looking.at(Bakery::Around.reminders(Bakery::RemindStaff.new(nil)))

    assert_equal [false, false], [without.possible, without.refused]
    assert_equal "This copy of Cakery can’t send notifications. Ask whoever set it up for one that can. The oven in Cakery shows how many minutes a cake still needs.", without.why_not
    refute_match(/another device/, without.about)
    assert_match(/another device/, Looking.at(Bakery::Around.reminders(Bakery::RemindStaff.new(nil), shared: true)).about)
    assert_match(/The sample orders make no notifications/, with_the_sample.about)
  end

  def with_the_sample
    staff = Bakery::RemindStaff.new(nil)
    staff.about(Bakery::Sample.records)
    Looking.at(Bakery::Around.reminders(staff))
  end

  def test_what_an_owner_hears_of_the_sharing
    sharing = Looking.at(Bakery::House.new(@records, history: @history, share: BakeryParts.share(@records, FakeSharing.new), presenters: Bakery::Presenters::Mac.new).sharing)

    assert_equal ["Your Bakery Was Deleted from iCloud", "Share It Again", true], sharing.news.then { |news| [news.title, news.button, news.urgent] }
    assert_equal sharing.news.title, sharing.headline
    assert_nil Looking.at(house.sharing).news
  end
end
