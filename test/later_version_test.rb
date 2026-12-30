# frozen_string_literal: true

# What a later version of the app shares never keeps this one from its work.
require "minitest/autorun"
require "tmpdir"
require_relative "looking"
require_relative "showpiece_parts"
require_relative "order_parts"
require_relative "recipe_parts"
require_relative "forgotten"
require_relative "pantry_parts"
require_relative "on_record"
require_relative "support/known_bugs"
require_relative "sharing_device"
require_relative "worded"
require_relative "bakery_parts"

class LaterVersionTest < Minitest::Test
  include Worded

  def setup
    @place = Dir.mktmpdir
    @cloud = FakeCloud.new
    @phone = SharingDevice.new(@cloud, path("Phone")).begin
    @order = @phone.take_order("Wren Vale")
    @phone.edit(@order).change(paid: true)
    @phone.look
    @changes = 0
  end

  def teardown
    @phone.folder.close
    FileUtils.remove_entry(@place)
  end

  def path(name) = File.join(@place, name)
  def records = @phone.records
  def finish(work) = (nil while work.go_on)
  def on_disk(name) = Dir[File.join(path(name), "**", "*")].select { |file| File.file?(file) }.map { |file| File.binread(file) }.join

  # A device with a later version shares a change, with the fields of each thing that it writes. `over`
  # are the changes that its values replace, where this device lacks one of them.
  def later(*things, over: nil)
    id = "later-#{@changes += 1}"
    set = things.map { |kind, thing, fields| [kind, thing, fields.to_h { |field, value| [field, [value, over || @phone.folder.book.facts.over([kind, thing], field)]] }] }
    text = JSON.generate({ "id" => id, "at" => 2_000_000_000_000 + @changes, "act" => "Something Later", "set" => set })
    @cloud.account("ada").then { |one| (one.records[id] = [:change, text]) && (one.log << id) }
    @phone.look
  end

  # Does all that an owner can do with the whole bakery, while the block looks at what a screen shows.
  def assert_goes_on(before = yield)
    assert_equal [:shared, before], [@phone.kind, yield]
    @phone.open_again
    @phone.look

    assert_equal [:shared, before], [@phone.kind, yield]
    finish(@phone.folder.copy_to(path("Copy")))
    @phone.open_again do
      Bakery::Folder.erase(path("Phone"))
      finish(Bakery::Folder.bring_back(path("Copy"), path("Phone")))
    end

    assert_equal before, yield, "from the copy"
    @phone.look

    assert_equal [:shared, before], [@phone.kind, yield]
    gone = @phone.take_order("Ansel Birch")
    Forgotten.call(records, @phone.folder, OnRecord.order(records, gone).customer.id)

    refute_includes on_disk("Phone"), "Ansel"
    records.write("Delete Order", { ["order", gone] => { "here" => nil } })
    @phone.look

    assert_equal [:shared, before], [@phone.kind, yield]
    FileUtils.rm_rf(path("Copy"))
  end

  # What a screen shows of the order, the pantry, and the showpieces.
  def shown = [records.orders.all.map { |order| [order.customer.name, order.price, order.received] }, records.shelves.pantry.on_shelf("flour"), records.showpieces.all.map { |idea| Bakery::Words.size(idea.cake) }]

  def test_a_thing_of_a_kind_that_this_version_does_not_know_can_be_forgotten
    later(["guest", "g1", { "here" => true, "name" => "Fern Hollow", "seat" => 4 }])
    later(["guest", "g1", { "forgotten" => true, "here" => nil, "name" => nil }])

    refute_includes on_disk("Phone"), "Fern"
    assert_goes_on { shown }
  end

  def test_words_of_a_forgotten_thing_of_an_unknown_kind_that_arrive_late_are_taken_out
    later(["guest", "g1", { "forgotten" => true, "here" => nil }])
    later(["guest", "g1", { "name" => "Fern Hollow" }])

    refute_includes on_disk("Phone"), "Fern"
    refute_includes @cloud.words, "Fern"
    assert_goes_on { shown }
  end

  # A later version knows of its fields which say nothing of anybody.
  def test_what_a_later_version_keeps_of_a_thing_stays_when_it_forgets_that
    later(["guest", "g1", { "here" => true, "name" => "Fern Hollow", "seat" => 4 }], ["order", @order, { "boxes" => 2, "ribbon" => "For Fern" }])
    later(["guest", "g1", { "forgotten" => true, "here" => nil, "name" => nil, "kept" => ["seat"] }], ["order", @order, { "forgotten" => true, "ribbon" => nil, "kept" => %w[boxes notes] }])
    later(["guest", "g1", { "name" => "Fern Hollow", "seat" => 5 }], ["order", @order, { "boxes" => 3, "notes" => "Call Fern", "ribbon" => "For Fern" }])

    assert_equal [5, 3, nil], [OnRecord.fields(records, "guest", "g1")["seat"], *OnRecord.fields(records, "order", @order).values_at("boxes", "notes")]
    [on_disk("Phone"), @cloud.words].each { |words| refute_includes words, "Fern" }
    assert_goes_on { [shown, OnRecord.fields(records, "guest", "g1"), OnRecord.fields(records, "order", @order)] }
  end

  def test_what_a_later_version_keeps_stays_when_this_one_forgets_the_thing_or_the_change_stays_out
    later(["order", @order, { "boxes" => 2, "ribbon" => "For Fern", "kept" => ["boxes"] }], ["guest", "g1", { "here" => true, "name" => "Fern Hollow", "seat" => 4 }])
    later(["guest", "g1", { "forgotten" => true, "here" => nil, "kept" => ["seat"] }], ["order", @order, { "pickup" => ODD_DAY }])
    forget_customer(OnRecord.order(records, @order).customer.id)

    assert_equal [:strange, 2, 4], [@phone.kind, OnRecord.fields(records, "order", @order)["boxes"], OnRecord.fields(records, "guest", "g1")["seat"]]
    [on_disk("Phone"), @cloud.words].each { |words| refute_includes words, "For Fern" }
    refute_includes on_disk("Phone"), "Fern"
  end

  # What another device with a later version shares as a photo, which has its name in a thing.
  def later_photo(bytes)
    name = Bakery::Photos.name(bytes)
    @cloud.account("ada").then { |one| (one.records[name] = [:photo, bytes]) && (one.log << name) }
    name
  end

  # With the rest of the bakery, so that nobody loses it who has only this device or a copy.
  def test_the_photo_of_a_thing_that_this_version_does_not_know_stays_with_it
    later(["guest", "g1", { "here" => true, "photo" => later_photo("a face") }])

    assert_goes_on { [records.photos[Bakery::Photos.name("a face")], shown] }
    @cloud.delete("ada")
    @phone.look
    @phone.sharing.go_ahead
    @phone.run

    assert_equal [:shared, true], [@phone.kind, @cloud.words.include?("a face")]
  end

  def test_the_photo_of_a_thing_that_this_version_does_not_know_goes_once_that_is_forgotten
    name = later_photo("a face")
    @phone.edit(@order).add_photo("a cake")
    cake = OnRecord.order(records, @order).photo
    later(["guest", "g1", { "here" => true, "photo" => name }], ["guest", "g2", { "here" => true, "photo" => cake }])
    later(*%w[g1 g2].zip([name, cake]).map { |id, photo| ["guest", id, { "forgotten" => true, "here" => nil, "photo" => nil, "photos_gone" => [photo] }] })

    assert_equal [cake], Dir.children(File.join(path("Phone"), "Photos"))
    refute_includes @cloud.words, "a face"
    assert_goes_on { [records.photos[cake], records.photos[name]] }
  end

  # What a later version could write beside what this one knows, with names of photos in it.
  def test_a_photo_stays_with_the_bakery_whichever_field_has_its_name
    front, back, cut = ["a front", "a back", "a cut"].map { |bytes| later_photo(bytes) }
    later(["order", @order, { "finished" => front, "sides" => [["back", { "picture" => back }]], "work" => { **OnRecord.fields(records, "order", @order)["work"], "cut" => cut } }])

    assert_goes_on { [[front, back, cut].map { |name| records.photos[name] }, shown] }
    @cloud.delete("ada")
    @phone.look
    @phone.sharing.go_ahead
    @phone.run
    ["a front", "a back", "a cut"].each { |bytes| assert_includes @cloud.words, bytes }
  end

  def forget_customer(id) = Forgotten.call(records, @phone.folder, id) && @phone.look

  def test_whoever_is_forgotten_here_leaves_no_photo_whichever_field_has_its_name
    front, cut, cake, before = ["a front", "a cut", "a cake", "one before"].map { |bytes| later_photo(bytes) }
    later(["order", @order, { "finished" => before }])
    later(["order", @order, { "finished" => front, "sides" => [cake], "work" => { **OnRecord.fields(records, "order", @order)["work"], "cut" => cut } }],
          ["guest", "g1", { "here" => true, "pictures" => { "cake" => cake } }])
    forget_customer(OnRecord.order(records, @order).customer.id)

    assert_equal [cake], Dir.children(File.join(path("Phone"), "Photos"))
    ["a front", "a cut", "one before"].each { |bytes| refute_includes @cloud.words, bytes }
    assert_includes @cloud.words, "a cake"
    assert_goes_on { [records.photos[cake], shown] }
  end

  # Such a change can come before somebody is forgotten, and after that.
  def test_whoever_is_forgotten_here_leaves_no_photo_in_a_change_that_makes_no_sense
    customer = OnRecord.order(records, @order).customer.id
    add = lambda do |bytes|
      later(["order", @order, { "photo" => later_photo(bytes), "pickup" => ODD_DAY }],
            ["order", "o9", { "here" => true, "number" => 9, "customer" => customer, "photo" => later_photo("#{bytes} too") }])
    end
    add.call("a face")
    forget_customer(customer)
    [on_disk("Phone"), @cloud.words].each { |words| refute_includes words, "face" }
    add.call("another face")
    @phone.look
    [on_disk("Phone"), @cloud.words].each { |words| refute_includes words, "face" }
    changes = @phone.ids
    2.times { @phone.open_again && @phone.look }

    assert_equal changes, @phone.ids, "it forgets once"
  end

  # What a later version could note of a cake that it baked, at a stage of its own.
  def baked(stage: "Cooling", **more)
    { "stage" => stage, "used" => { "flour" => 1.0 }, "since" => 1_804_000_000, "phases" => [["Bake", 35, "fan"], ["Rest", 5]], "baked" => [["6"], "Round", ["vanilla"], "jam"], "rack" => 2, **more }
  end

  def work_now = OnRecord.fields(records, "order", @order)["work"]
  def page = OrderParts.page(@phone.edit(@order))
  def oven = OrderParts.oven(records, history: @phone.history)

  # The stage, the next act, what somebody should know, and what waits for the oven.
  def stage_shown = [page.now.line.stage, page.now.next_step, page.warnings, oven.waiting.map(&:id), oven.takes.include?(@order), oven.takes.any?]

  def test_a_cake_at_a_stage_that_this_version_does_not_know_is_never_baked_again
    before = records.shelves.pantry.left("flour")
    later(["order", @order, { "work" => baked }])
    taken = [before, records.shelves.pantry.left("flour"), records.shelves.pantry.on_shelf("flour")]

    assert_equal ["Cooling", "Hand Over", [], [], false, false], stage_shown
    assert_equal [-1.0, -1.0, -1.0], taken
    assert_goes_on { [shown, stage_shown, work_now] }
  end

  # It counts as one to bake for the pantry, and only the later version knows how it goes on.
  def test_a_cake_that_took_nothing_at_such_a_stage_has_its_ingredients_put_by_and_is_not_offered_to_the_oven
    later(["order", @order, { "work" => { **work_now, "stage" => "Confirmed" } }])

    assert_equal ["Confirmed", "Hand Over", [], [], false, false], stage_shown
    assert_equal [0.0, -1.0], [records.shelves.pantry.on_shelf("flour"), records.shelves.pantry.left("flour")]
    assert_equal 0, @phone.edit(@order).usual_fee
  end

  def test_whatever_somebody_does_with_such_an_order_keeps_what_was_noted_of_it
    later(["order", @order, { "work" => baked }])
    edit = @phone.edit(@order)
    { -> { edit.change(notes: "Call first") } => baked, -> { edit.change_cake(tiers: 2) } => baked, -> { edit.take_payment(100) } => baked,
      -> { edit.cancel } => baked, -> { edit.advance } => baked(stage: "Handed Over"), -> { edit.hand_over_paid } => baked(stage: "Handed Over") }.each do |act, after|
      act.call

      assert_equal after, work_now
      @phone.history.undo

      assert_equal baked, work_now
    end
    assert_equal edit.order.price, edit.usual_fee
  end

  # Whoever takes the money for it is asked as for one that is ready.
  def test_such_an_order_is_not_handed_over_unpaid_without_a_word
    @phone.edit(@order).change(paid: false)
    later(["order", @order, { "work" => baked }])

    controller, question = OrderParts.moving_on(@phone.edit(@order))
    controller.advance

    assert_equal "Wren Vale has yet to pay $68.", question.title
  end

  def test_what_a_later_version_notes_of_the_baking_stays_at_each_stage_that_this_one_knows
    later(["order", @order, { "work" => baked(stage: "Decorating") }])

    assert_empty page.warnings
    @phone.edit(@order).advance

    assert_equal baked(stage: "Ready"), work_now
    @phone.edit(@order).change_cake(tiers: 2)

    assert_equal baked(stage: "Ordered"), work_now
    later(["order", @order, { "work" => baked(stage: "Ready", "baked" => { "tiers" => 3 }) }])

    assert_empty page.warnings
    later(["order", @order, { "work" => baked(stage: "Ready", "baked" => [["9"], "Round", ["vanilla"], "jam"]) }])

    assert_match(/\AThe cake was baked before the order changed/, page.warnings.first)
  end

  def test_more_minutes_for_a_cake_leave_the_rest_of_its_baking_as_it_was
    later(["order", @order, { "work" => baked(stage: "Baking", "since" => records.clock.now.to_i) }])
    OrderParts.answers(records, history: @phone.history).answer(@order, "5")

    assert_equal [baked["phases"], 2, "jam"], [work_now["phases"].first(2), work_now["rack"], work_now["baked"].last]
  end

  def test_today_shows_a_stage_that_this_version_does_not_know_by_its_name
    today = records.clock.now.strftime("%Y-%m-%dT18:00")
    later(["order", @order, { "pickup" => today, "work" => baked }])
    other = @phone.take_order("Imogen Hart", pickup: records.clock.now + 3600)
    later(["order", other, { "work" => baked(stage: "In the Oven") }])
    third = @phone.take_order("Ansel Birch", pickup: records.clock.now + 3600)
    2.times { @phone.edit(third).advance if @phone.edit(third).order.stage.name == "Ordered" }
    steps = Bakery::House.new(records, history: FakeHistory.new, presenters: Bakery::Presenters::Mac.new).then { |house| Looking.at(house.today).steps }

    assert_equal({ "Cooling" => ["Wren Vale"], "In the Oven" => ["Ansel Birch", "Imogen Hart"] }, steps.transform_values { |lines| lines.map(&:customer).sort })
  end

  def test_a_change_with_a_stage_that_is_no_name_stays_out
    [nil, "", 3].each { |stage| later(["order", @order, { "work" => baked(stage:) }]) }

    assert_equal [:strange, "Ordered"], [@phone.kind, page.now.line.stage]
  end

  # A step that this version lacks, and what a later one says of one that it has.
  def test_another_time_of_the_oven_s_leaves_the_rest_of_its_program_as_it_is
    program = [["Preheat", 350], ["Steam", 5, { "at" => 0 }], ["Bake", 35, "fan"]]
    later([*Bakery::Settings::PLACE, { "phases" => program }])
    set = ->(kind, amount) { oven.set(kind, amount) && OnRecord.fields(records, *Bakery::Settings::PLACE)["phases"] }

    assert_equal [["Preheat", 350], ["Steam", 5, { "at" => 0 }], ["Bake", 40, "fan"]], set.call("Bake", 40)
    assert_equal [["Preheat", 350], ["Steam", 5, { "at" => 0 }], ["Bake", 40, "fan"], ["Cool", 20]], set.call("Cool", 20)
    assert_equal [["Steam", 5, { "at" => 0 }], ["Bake", 40, "fan"], ["Cool", 20]], set.call("Preheat", nil)
    assert_equal [["Preheat", 300], ["Steam", 5, { "at" => 0 }], ["Bake", 40, "fan"], ["Cool", 20]], set.call("Preheat", 300)
    @phone.edit(@order).advance

    assert_equal ["Steam", 5, { "at" => 0 }], work_now["phases"][1]
    @phone.look
    assert_goes_on { [shown, records.settings.oven.phases.map(&:to_field), work_now] }
  end

  # What a screen shows of the cake of an order, and of a showpiece like it.
  def cake_shown
    idea = records.showpieces.all.first.cake
    [form.piping_and_price, form.tiers, form.sizes, form.sizes?(form.sizes), form.message, idea.piping, idea.tiers, Bakery::Words.size(idea)]
  end

  def test_a_cake_with_more_than_this_version_offers_keeps_that_and_costs_what_it_does
    ShowpieceParts.show(records, OnRecord.order(records, @order).cake, name: "Tall", history: @phone.history)
    sizes = Array.new(13) { |at| [6 + at] }
    fields = { "piping" => 6, "sizes" => sizes }
    later(["order", @order, fields], ["idea", records.showpieces.all.first.id, fields])
    price = (13 * 60) + (30 * (0..12).sum) + (8 * 6 * 13)

    assert_equal ["6, $#{price.to_s.insert(1, ',')}", 13, sizes.join(", "), true, "", 6, 13, "13 tiers, round, #{sizes.join(', ')} inches"], cake_shown
    @phone.edit(@order).change_cake(message: "Bon Voyage")

    assert_equal([6, sizes], OnRecord.fields(records, "order", @order).then { |now| now.values_at("piping", "sizes") })
    @phone.look
    assert_goes_on { [shown, cake_shown] }
  end

  def form = OrderParts.cake_form(OrderParts.fill_in_cake(records, @phone.edit(@order)))
  def piping_and_tiers = OnRecord.order(records, @order).cake.then { |cake| [cake.piping, cake.tiers] }

  # A cake with more to each part than this version knows.
  RICHER = {
    "sizes" => [[9, 13, 4], [12, nil, { "tall" => 5 }]], "recipes" => [["vanilla", "Vanilla", "thin"], ["lemon", "Lemon"]], "icing" => [1.2, 0.5, -0.1, 0.3],
    "message" => "Oh dear Wren", "lettering" => [["Oh ", { "size" => 4.0, "color" => [1, 0, 0, 0.5], "style" => ["sparkling"] }], ["dear ", { "color" => "gold", "size" => 0.25 }], ["Wren", {}, { "at" => 3 }]]
  }.freeze

  def test_whatever_a_later_version_says_of_a_part_of_a_cake_stays_when_somebody_changes_another
    ShowpieceParts.show(records, OnRecord.order(records, @order).cake, name: "Tall", history: @phone.history)
    idea = ["idea", records.showpieces.all.first.id]
    [["order", @order], idea].each { |kind, id| later([kind, id, RICHER]) }

    assert_equal [:shared, "9 × 13 × 4, 12"], [@phone.kind, form.sizes]
    form.piping = 3
    form.font = "Marker Felt"
    form.add_flavor("carrot")
    draft = ShowpieceParts.draft(records, idea.last, history: @phone.history)
    draft.change_cake(piping: 3)
    draft.write_down

    [["order", @order], idea].each { |kind, id| assert_equal [3, *RICHER.except("recipes").values], OnRecord.fields(records, kind, id).values_at("piping", *RICHER.except("recipes").keys) }
    assert_equal [[*RICHER["recipes"], %w[carrot Carrot]], RICHER["recipes"]], [OnRecord.fields(records, "order", @order), OnRecord.fields(records, *idea)].map { |fields| fields["recipes"] }
    @phone.look
    assert_goes_on { [shown, cake_shown] }
  end

  def test_whoever_changes_one_tier_or_the_look_of_one_word_leaves_the_others_as_they_are
    later(["order", @order, RICHER])
    form.sizes = "9 × 13 × 4, 14"

    assert_equal [[9, 13, 4], [14]], OnRecord.fields(records, "order", @order)["sizes"]
    form.style_letters(8, 4, "bold", true)
    oh, dear, = RICHER["lettering"]

    assert_equal [oh, dear, ["Wren", { "style" => ["bold"] }, { "at" => 3 }]], OnRecord.fields(records, "order", @order)["lettering"]
    form.color_letters(3, 4, [0.0, 0.0, 1.0])

    assert_equal [oh, ["dear", { "color" => [0.0, 0.0, 1.0], "size" => 0.25 }], [" ", dear.last]], OnRecord.fields(records, "order", @order)["lettering"].first(3)
  end

  # Whoever makes letters bigger that are larger than any here would otherwise make them smaller.
  def test_letters_past_the_sizes_of_this_version_change_only_toward_them
    later(["order", @order, RICHER.slice("message", "lettering")])
    sizes = -> { form.pieces(0, 12).map(&:size) }
    form.size_letters(0, 3, 5.0)
    form.size_letters(3, 5, 0.2)

    assert_equal [4.0, 0.25, 1.0], sizes.call
    form.size_letters(0, 3, 2.0)
    form.size_letters(3, 5, 0.75)

    assert_equal [2.0, 0.75, 1.0], sizes.call
    form.size_letters(0, 3, 5.0)

    assert_equal [3.0, 0.75, 1.0], sizes.call
  end

  def test_a_package_keeps_what_a_later_version_says_of_it
    later(["ingredient", "flour", { "packages" => [["bag", "bags", 50, "blue"], ["sack", "sacks", 20, "red"]] }])
    form = RecipeParts.ingredient(records, "flour", history: @phone.history)
    form.name = "Fine Flour"
    form.put_package(Bakery::Input::Held.new(one: "bag", several: "bags", holds: 25), 0)
    form.write_down

    assert_equal ["Fine Flour", [["bag", "bags", 25, "blue"], ["sack", "sacks", 20, "red"]]], OnRecord.fields(records, "ingredient", "flour").values_at("name", "packages")
  end

  # A slider and a stepper stand at their end then, and a click there can come without a move.
  def test_a_control_writes_no_less_than_a_cake_has_before_somebody_moves_it
    later(["order", @order, { "piping" => 6, "sizes" => Array.new(13) { [6] } }])
    form.piping = form.most_piping
    form.step_tiers(form.most_tiers)

    assert_equal [6, 13], piping_and_tiers
    form.piping = 4
    form.step_tiers(11)

    assert_equal [4, 11], piping_and_tiers
    form.piping = form.most_piping
    form.step_tiers(form.most_tiers)

    assert_equal [5, 12], piping_and_tiers
  end

  def test_a_number_of_tiers_that_somebody_types_is_what_they_chose
    later(["order", @order, { "sizes" => Array.new(13) { [6] } }])
    form.tiers = 12

    assert_equal 12, piping_and_tiers.last
  end

  # What each kind of thing needs, or this version has to leave it out. The first release needs these, so
  # every later version of the app has to write them, whatever it writes beside them.
  NEEDED = {
    "order" => %w[number pickup discount prices work sizes shape recipes icing font piping],
    "idea" => %w[sizes shape recipes icing font piping],
    "payment" => %w[cents],
    "delivery" => %w[amount]
  }.freeze

  # What a screen would meet, and the Records don't: the fields of the order, of its customer, and of a flavor.
  ODD = { "message" => ["Hi"], "font" => 5, "icing" => %w[pink pink pink], "number" => "seven" }.freeze

  # As a later version leaves a file that this one could open quickly from what that one left beside it.
  def odd_file(key, field, value, by: "a later version")
    @phone.close
    FileUtils.rm_rf(path("Odd"))
    FileUtils.cp_r(path("Phone"), path("Odd"))
    @phone.open_again
    maker = Bakery::Checkpoint.method(:maker)
    journal = Bakery::Journal.open(path("Odd"))
    book = Bakery::Book.new(journal)
    book.write("Later", { ["order", "long"] => { "notes" => "x" * Bakery::Checkpoint::WORTH }, key => { field => value } })
    Bakery::Checkpoint.define_singleton_method(:maker) { by } if by
    nil while book.prepare
    Bakery::Checkpoint.define_singleton_method(:maker, &maker)
    book.close
    File.binread(File.join(path("Odd"), Bakery::Journal::NAME))
  end

  def test_a_file_or_a_copy_of_which_a_screen_can_not_show_a_part_is_refused_and_stays
    customer = ["customer", OnRecord.order(records, @order).customer.id]
    [*ODD.map { |field, value| [["order", @order], field, value] }, [customer, "phone", 5], [%w[flavor vanilla], "takes", { "flour" => "much" }]].each do |key, field, value|
      before = odd_file(key, field, value)
      why = assert_raises(Bakery::NotUnderstood, field) { Bakery::Folder.new(path("Odd")).records }

      assert_match(/A later version of the app may have made it. If so, update the app to open it/, reason_of(why))
      assert_raises(Bakery::NotUnderstood, field) { finish(Bakery::Folder.bring_back(path("Odd"), path("New"))) }
      assert_equal before, File.binread(File.join(path("Odd"), Bakery::Journal::NAME))
      refute Bakery::Folder.here?(path("New"))
    end
  end

  # Such a change comes before the order that it matters to, and would keep the bakery from opening then.
  def test_a_change_to_a_thing_that_no_order_has_yet_stays_out_when_an_order_could_not_be_shown_with_it
    customer = records.customers.all.first
    { ["customer", customer.id] => { "allergies" => "Milk" }, %w[flavor lemon] => { "contains" => "Milk", "takes" => { "flour" => "much" }, "method" => "Bake" },
      %w[ingredient flour] => { "contains" => 5, "place" => "Shelf", "packages" => [["bag"]], "room" => "wide" }, Bakery::Settings::PLACE => { "hours" => { "Bake" => "all" }, "oven_room" => "wide", "phases" => [["Steam", "long"]] } }.each do |(kind, id), fields|
      fields.each { |field, value| later([kind, id, { field => value }]) }
    end

    assert_equal [:strange, []], [@phone.kind, @phone.ids.grep(/later/)]
    id = OrderParts.take(records, history: @phone.history).call(customer:, allergy_free: true)
    @phone.edit(id).change_cake(flavors: records.flavors.all.map(&:name))
    @phone.open_again

    assert_equal 2, records.orders.all.size
  end

  # What this version made of a file can be shown, so it looks only at what came after that.
  def test_what_came_after_the_last_opening_is_looked_at_too
    odd_file(["order", @order], "notes", "Call first", by: nil)
    journal = Bakery::Journal.open(path("Odd"))
    book = Bakery::Book.new(journal)

    assert_equal [], book.fresh
    book.write("Later", { ["order", @order] => { "message" => ["Hi"] } })
    book.close

    assert_raises(Bakery::NotUnderstood) { Bakery::Folder.new(path("Odd")).records }
  end

  def test_what_is_in_no_form_that_this_version_knows_says_that_an_update_may_open_it
    FileUtils.mkdir_p(path("Odd"))
    ["age-encryption.org/v2\n-> scrypt\n", "SQLite format 3\0", "#{Bakery::Journal.line({ 'bakery' => 2 })}all else\n"].each do |bytes|
      File.binwrite(File.join(path("Odd"), Bakery::Journal::NAME), bytes)
      why = assert_raises(Bakery::CannotOpen) { finish(Bakery::Folder.bring_back(path("Odd"), path("New"))) }

      refute_kind_of Bakery::Damaged, why
      assert_match(/later version of the app.*[Uu]pdate the app to open it/, reason_of(why))
    end
    File.binwrite(path("Odd.age"), "age-encryption.org/v2\n-> scrypt\n")

    assert_match(/later version.*update the app/, reason_of(assert_raises(Bakery::CannotOpen) { finish(Bakery::Folder.bring_back(path("Odd.age"), path("New"))) }))
  end

  # The fields of one thing of each kind that this version writes, with all that somebody can fill in.
  def one_of_each_kind
    phone = @phone.history
    PantryParts.stock(records, history: phone).restock("Flour", 1, records.shelves.pantry["flour"].packages.first)
    ShowpieceParts.show(records, OnRecord.order(records, @order).cake, name: "Tall", history: phone)
    BakeryParts.name_people(records).call_me("Ada")
    BakeryParts.set_up(records, history: phone).then { |set| set.rename("Crumb") || { tiers_a_day: 9, oven_room: 2, first_tier: 1, bake: 3 }.each { |name, number| set.set_number(name, number) } }
    OrderParts.oven(records, history: phone).set("Bake", 30)
    facts = @phone.folder.book.facts
    facts.kinds.to_h { |kind| [kind, facts.all(kind).then { |all| all.values.last if all.any? }] }
  end

  def test_what_a_later_version_has_to_write_is_what_this_one_needs
    one_of_each_kind.each do |kind, fields|
      needed = (fields.keys - ["here"]).reject { |field| sense?([kind, "x", fields.except(field)]) }

      assert_equal NEEDED.fetch(kind, []).sort, needed.sort, kind
    end
  end

  def sense?(*things)
    writes = things.to_h { |kind, id, fields| [[kind, id], fields.transform_values { |value| Bakery::Write.new(value, []) }] }
    Bakery::Sense.new(Bakery::Facts.new).split([Bakery::Change.new(id: "x", at: 1, act: "Later", writes:)]).last.empty?
  end

  # A day that this version can't read, as a later one could write it.
  ODD_DAY = "2027-W09-1T12:00"

  # As after an update of the app, for as long as the block takes: it can read such a day.
  def updated
    forms = Bakery::Forms.singleton_class
    before = Bakery::Forms.method(:pickup)
    forms.define_method(:pickup) { |text| before.call(text == ODD_DAY ? "2027-03-01T12:00" : text) }
    yield
  ensure
    forms.define_method(:pickup, before)
  end

  # Something that this version can't do without isn't there. Whatever comes with it and after it is.
  def test_a_change_that_makes_no_sense_here_holds_up_nothing_else
    pickup = OnRecord.fields(records, "order", @order)["pickup"]
    @phone.cloud.online = false
    later(["order", @order, { "pickup" => ODD_DAY }])
    later(["order", @order, { "notes" => "Call first" }])
    @phone.cloud.online = true
    @phone.look
    later(["customer", "c1", { "here" => true, "name" => "Ansel Birch" }])
    @phone.take_order("Imogen Hart")
    @phone.look

    assert_equal [:strange, pickup, "Call first"], [@phone.kind, *OnRecord.fields(records, "order", @order).values_at("pickup", "notes")]
    assert_equal ["Ansel Birch", "Imogen Hart", "Wren Vale"], records.customers.all.map(&:name)
    assert_includes @cloud.words, "Imogen Hart"
    refute_includes @phone.ids, "later-1"
    @phone.open_again

    assert_equal ["Imogen Hart", "Wren Vale"], @phone.names
  end

  # What each start of the app and each look brings again.
  def test_somebody_hears_once_that_the_app_needs_an_update_and_finds_it_afterward
    share = -> { BakeryParts.share(records, @phone.sharing) }
    look = -> { [].tap { |heard| share.call.ask_for_news { |news| heard << news&.kind } && @phone.run } }
    needs = :strange
    later(["order", @order, { "pickup" => ODD_DAY }])

    assert_equal [needs, [needs], [nil]], [share.call.headline&.kind, look.call, look.call]
    later(["order", @order, { "pickup" => ODD_DAY }])
    @phone.open_again

    assert_equal [[nil], nil, needs, false], [look.call, share.call.headline, share.call.news.kind, share.call.up_to_date?]
    updated do
      @phone.open_again
      @phone.look

      assert_equal [nil, true], [share.call.headline, share.call.up_to_date?]
    end
    later(["order", @order, { "pickup" => "2028" }])

    assert_equal needs, share.call.headline&.kind
    Bakery::Around.sharing(share.call, Bakery::Presenters::Mac.new).first.seen

    assert_nil share.call.headline
  end

  # A bakery that came from iCloud with something in it that this version can't read.
  def test_a_bakery_is_not_on_its_way_again_at_each_start
    later(["order", @order, { "pickup" => ODD_DAY }])
    other = SharingDevice.new(@cloud, path("Other")).begin
    other.open_again

    assert_equal :catching_up, other.kind
  ensure
    other&.folder&.close
  end

  # The other device wrote the notes twice, one time after the other, and the first stays out.
  bug "An order whose change is missing says that somebody else wrote a field too, when nobody did",
      :test_an_order_whose_change_is_missing_says_of_nobody_that_they_wrote_at_the_same_time
  def test_an_order_whose_change_is_missing_says_of_nobody_that_they_wrote_at_the_same_time
    @phone.edit(@order).change(notes: "Call first")
    @phone.look
    later(["order", @order, { "notes" => "Ring twice", "pickup" => ODD_DAY }])
    later(["order", @order, { "notes" => "Ring twice, then knock" }], over: ["later-1"])

    assert_equal [:strange, "Ring twice, then knock"], [@phone.kind, OnRecord.order(records, @order).notes]
    assert_empty cautions(OrderParts.cautions(records).of(OnRecord.order(records, @order))).grep(/ also /)
  end

  # Whoever was forgotten can be in a change with something that makes no sense, and be known to this
  # device by no other name than that of their thing.
  def test_somebody_is_forgotten_by_a_change_that_makes_no_sense_otherwise
    name = later_photo("a face")
    customer = OnRecord.order(records, @order).customer.id
    @phone.edit(@order).add_photo("a cake")
    later(["order", "o9", { "here" => true, "number" => 9, "photo" => name }])
    later(["customer", customer, { "forgotten" => true, "here" => nil, "name" => nil }],
          ["order", @order, { "forgotten" => true, "photo" => nil, "pickup" => ODD_DAY }],
          ["order", "o9", { "forgotten" => true, "photos_gone" => [name] }])

    assert_equal [:strange, ["Forgotten Customer"]], [@phone.kind, @phone.names]
    %w[Wren face cake].each { |words| refute_includes on_disk("Phone"), words }
    @phone.take_order("Imogen Hart")
    @phone.run

    assert_includes @cloud.words, "Imogen Hart"
    changes = @phone.ids
    2.times { @phone.open_again && @phone.look }

    assert_equal changes, @phone.ids, "it forgets once"
  end

  # The other device has had all of it from the beginning.
  def test_what_made_no_sense_comes_by_itself_after_an_update_and_all_devices_have_the_same
    later(["order", "o9", { **OnRecord.fields(records, "order", @order), "number" => 9, "pickup" => ODD_DAY }])
    later(["order", "o9", { "notes" => "Call first" }])
    later(["order", @order, { "pickup" => ODD_DAY, "notes" => "Ring twice" }])
    @phone.edit(@order).change(rush: true)
    @phone.look
    later(["order", @order, { "notes" => "Never mind" }])

    assert_equal [:strange, 1], [@phone.kind, records.orders.all.size]
    updated do
      @phone.open_again
      @phone.look
      other = SharingDevice.new(@cloud, path("Other")).begin
      @phone.look

      assert_equal [:shared, 2, "Never mind"], [@phone.kind, records.orders.all.size, OnRecord.order(records, @order).notes]
      assert_equal(*[@phone, other].map { |one| [one.ids, one.records.orders.all.sort_by(&:id), one.folder.book.facts.all("order").values.map { |fields| fields.sort_by(&:first) }.sort_by(&:to_s)] })
    ensure
      other&.folder&.close
    end
  end

  # A later version can write words into any of them that this one has none in.
  def test_the_money_the_pantry_and_the_showpieces_stay_when_their_words_are_forgotten
    PantryParts.stock(records, history: @phone.history).restock("Flour", 40)
    ShowpieceParts.show(records, OnRecord.order(records, @order).cake.with(message: "For Fern"), name: "Fern’s", history: @phone.history)
    @phone.look
    before = shown
    things = %w[payment delivery idea].map { |kind| [kind, OnRecord.book(records).ids(kind).first] }
    later(*things.map { |kind, id| [kind, id, { "note" => "Call Fern" }] })
    later(*things.map { |kind, id| [kind, id, { "forgotten" => true, "note" => nil }] })

    assert_equal [40, 1], [records.shelves.pantry.on_shelf("flour"), records.showpieces.all.size]
    refute_includes on_disk("Phone"), "Fern"
    assert_goes_on(before) { shown }
  end
end
