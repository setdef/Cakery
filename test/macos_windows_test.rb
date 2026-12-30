# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

# What becomes of the office's windows as they close. It shows none of them.
require "fileutils"
require "minitest/autorun"
require "tmpdir"
require_relative "looking"
require_relative "support/known_bugs"
require_relative "fake_history"
require_relative "../lib/main/core"
require_relative "../lib/main/macos"
require_relative "nothing_unheard"
require_relative "on_record"

class MacOSWindowsTest < Minitest::Test
  Build = Bakery::MacOS::Build
  FOLDER = File.expand_path("../lib/screens/macos", __dir__)

  def setup = Step::NSApplication.shared_application

  # What the piping of the order is once somebody has set the slider of its form to a step, where a
  # later version of the app gave the cake one more than the most that this one offers.
  def piping_after_choosing(step)
    order = desk.house.then { MacOS::OneOrder.new(desk).tap { |one| one.show("sample-3") } }
    records = desk.house.instance_variable_get(:@records)
    records.write("Later", { ["order", "sample-3"] => { "piping" => Bakery::Cake::PIPING.end + 1 } })
    fields = MacOS::CakeFields.new(order)
    fields.show(order.form)
    slider = find(fields.view, Step::NSSlider)
    slider.integer_value = step
    slider.send_action(slider.action, to: slider.target)
    OnRecord.order(records, "sample-3").cake.piping
  end

  def find(view, kind) = view.is_a?(kind) ? view : view.subviews.to_a.lazy.filter_map { |one| find(one, kind) }.first

  bug "The most piping that this version offers can't be chosen for a cake that has more, before somebody has chosen another",
      :test_the_most_piping_that_is_offered_can_be_chosen_for_a_cake_with_more
  def test_the_most_piping_that_is_offered_can_be_chosen_for_a_cake_with_more
    offered = Bakery::Cake::PIPING
    chosen = (offered.begin..offered.end + 1).map { |step| piping_after_choosing(step) }

    assert_includes chosen, offered.end
  end

  def test_appkit_releases_no_window_as_it_closes
    # Kept, since a view controller that a window's title is bound to can't go yet.
    page = @page = Step::NSViewController.new
    page.view = Step::NSView.new
    @window = Build.window(page)

    refute_predicate @window, :released_when_closed?
    refute_predicate Build.news("Bakery", Build.label("The bakery opens.")), :released_when_closed?
  end

  def test_a_window_that_only_says_something_goes_once_it_is_closed
    windows = elsewhere { Array.new(3) { Build.news("Bakery", Build.label("The bakery opens.")).then { |window| window.close || Step::WeakRef.new(window) } } }
    5.times { elsewhere { Step.cf_run_loop_run_in_mode(Step::KCFRunLoopDefaultMode, 0.01, false) } && GC.start }

    # A value that is left in a register can keep one.
    assert_operator windows.count(&:weakref_alive?), :<=, 1
  end

  # What the office is to its windows here.
  class Office
    def closed(_window) = nil
    def share = nil
    def together = nil
    def places = []
  end

  # An owner who isn't alone in the bakery, and an iCloud that never answers.
  class InCompany < Office
    PEOPLE = Bakery::ViewModels::People.new.tap do |people|
      people.title = "People in the Bakery"
      people.spoken = "People in the Bakery, 2"
      people.bakery = "Bakery"
      people.everyone = [Bakery::ViewModels::Colleague.new("You", "Owner")] * 2
      people.company = { "ada" => true }
      people.together = true
    end

    attr_reader :made

    def look = nil
    def watch = nil
    def provide(_place) = nil
    def together = @made = MacOS::Together.new([self, PEOPLE], [self, nil], self, self)
  end

  MacOS = Bakery::MacOS

  # A desk for a bakery of its own, since whatever holds one of its windows goes with it.
  def desk = @desk ||= another_desk
  def another_desk = Bakery::UndoHistory.new.then { |history| MacOS::Desk.new(Bakery::House.new(Bakery::Sample.records, history:, presenters: Bakery::Presenters::Mac.new), history, MacOS::Forgetful.new) }

  # What somebody closes, by its name, and closing it.
  def closed
    house = desk.house
    { **%w[Customer Cake Payment].to_h { |tab| ["an order at #{tab}", -> { order_at(tab).tap { |order| order.window.close } }] },
      "the office" => -> { MacOS::MainWindow.new(another_desk, Office.new).tap { |main| MacOS::Sidebar::ROOMS.each { |room| main.go_to(room) } && main.window.close } },
      "the button for who else is in the bakery" => -> { InCompany.new.tap { |office| MacOS::MainWindow.new(another_desk, office).window.close }.made },
      "the settings" => -> { MacOS::Settings.new(another_desk, nil, "/").tap { |settings| settings.window.close } },
      "an order's that nobody asked for" => -> { ahead_of(another_desk).tap(&:get_ready).tap { turn_until_made(1) }.then { |ahead| ahead.take(:order).tap { |order| ahead.let_go || order.show("sample-3").window.close } } },
      "an order's that was half made" => -> { half_made.then { |ahead| ahead.instance_variable_get(:@ready).fetch(:order).tap { ahead.let_go } } },
      "a new order" => -> { MacOS::NewOrderWindow.new(Office.new, MacOS::Drafting.new(house)).tap { |order| order.window.close } },
      **{ "a flavor" => -> { MacOS::FlavorSheet.new(house.recipe("lemon")) }, "an ingredient" => -> { MacOS::IngredientSheet.new(house.ingredient("flour")) }, "a customer" => -> { MacOS::CustomerSheet.new(house.customer_form("imogen")) },
          "a shelf" => -> { MacOS::ShelfSheet.new(*house.shelf_entry("flour")) }, "a showpiece" => -> { MacOS::ShowpieceSheet.new(house.showpiece("sample-1")) { nil } } }
        .transform_values { |make| -> { make.call.sheet.tap { |sheet| sheet.window.close } } } }
  end

  def ahead_of(desk, **) = MacOS::Ahead.new({ order: -> { @made = @made.to_i + 1 and MacOS::OrderWindow.new(desk, Office.new) } }, quiet: -> { true }, **)

  # Whoever is about to click would wait for it.
  def test_nothing_is_made_while_somebody_touches_the_mac
    quiet = false
    once = []
    ahead = ahead_of(desk, quiet: -> { quiet }, once: [-> { once << :room }, -> { once << :tab }])
    @made = 0
    ahead.get_ready
    5.times { elsewhere { Step.cf_run_loop_run_in_mode(Step::KCFRunLoopDefaultMode, 0.12, false) } }

    assert_equal [0, []], [@made, once]
    quiet = true
    400.times { once.size < 2 && elsewhere { Step.cf_run_loop_run_in_mode(Step::KCFRunLoopDefaultMode, 0.05, false) } }

    assert_equal [1, %i[room tab]], [@made, once]
    ahead.take(:order).window.close
    turn_until_made(1)

    assert_equal %i[room tab], once
  ensure
    ahead&.let_go
  end

  # What is made ahead once so many parts of an order's window are there.
  def half_made(parts = 2)
    turns = 0
    ahead_of(another_desk, quiet: -> { (turns += 1) <= parts }).tap do |ahead|
      ahead.get_ready
      200.times { turns <= parts && elsewhere { Step.cf_run_loop_run_in_mode(Step::KCFRunLoopDefaultMode, 0.05, false) } }
    end
  end

  # Each part is made in a turn of its own, so somebody can come between two of them.
  def test_a_window_that_is_half_made_is_made_whole_for_somebody_who_opens_an_order
    ahead = half_made
    order = @order = ahead.instance_variable_get(:@ready).fetch(:order)

    assert_nil order.instance_variable_get(:@window)
    assert_same order, ahead.take(:order)
    refute_nil order.instance_variable_get(:@window)
    assert_equal Looking.at(desk.house.order("sample-3")).customer, order.show("sample-3").window.title
  ensure
    ahead&.let_go
    order&.window&.close
  end

  def test_the_settings_are_made_in_parts_and_whole_for_whoever_asks
    settings = @settings = MacOS::Settings.new(another_desk, nil, "/")
    parts = settings.parts
    parts.first.call

    assert_equal %w[Bakery Prices Office Notifications], settings.tabs.tab_view_items.to_a.map(&:label)
    parts.drop(1).each(&:call)

    assert_equal 4, settings.tabs.tab_view_items.count
  ensure
    settings&.window&.close
  end

  # AppKit gives a view its place only once it has a size.
  def test_a_room_and_a_tab_that_nobody_has_seen_are_made_ahead
    main = @main = MacOS::MainWindow.new(another_desk, Office.new)
    seen = -> { [main.rooms.values, main.form.tabs.child_view_controllers.to_a].map { |all| all.count(&:view_loaded?) } }

    refute_equal [8, 3], seen.call
    main.unseen.each(&:call)

    assert_equal [8, 3], seen.call
    assert_operator main.room("Pantry").table.rows_in_rect(main.room("Pantry").table.visible_rect).length, :>, 5
    main.go_to("Pantry")

    assert_equal 9, main.room("Pantry").table.number_of_rows
  end

  # The form of an order shows only beside orders.
  def test_the_tabs_of_an_order_are_made_ahead_for_somebody_who_left_the_office_in_the_pantry
    desk = another_desk
    desk.memory["room"] = "Pantry"
    main = @main = MacOS::MainWindow.new(desk, Office.new)

    refute_predicate main.form, :view_loaded?
    main.unseen.each(&:call)

    assert(main.form.tabs.child_view_controllers.to_a.all?(&:view_loaded?))
  end

  # Has the app do nothing until so many windows were made ahead.
  def turn_until_made(count)
    @made = 0
    400.times { @made < count && elsewhere { Step.cf_run_loop_run_in_mode(Step::KCFRunLoopDefaultMode, 0.05, false) } }
  end

  def test_a_window_that_was_made_ahead_shows_the_order_that_somebody_opens
    ahead = ahead_of(desk)
    ahead.get_ready
    turn_until_made(1)
    window = @window = ahead.take(:order)

    assert_equal 1, @made
    desk.house.form("sample-3").first.tiers(3)
    window.show("sample-3")

    assert_equal [Looking.at(desk.house.order("sample-3")).customer, "sample-3", 3], [window.window.title, window.id, window.cake.cake.tiers]
    desk.house.form("sample-3").first.tiers(2)

    assert_equal 2, window.cake.cake.tiers
    turn_until_made(1)

    refute_same window, ahead.take(:order)
  ensure
    ahead&.let_go
    window&.window&.close
  end

  def test_a_new_order_s_window_that_was_made_ahead_begins_with_what_somebody_chose
    drafting = MacOS::Drafting.new(desk.house)
    window = @window = MacOS::NewOrderWindow.new(Office.new, drafting)
    before = drafting.filling
    window.fill_in(showpiece: "sample-1")

    refute_same before, drafting.filling
    assert_equal Looking.at(desk.house.draft(showpiece: "sample-1")).tiers, window.draft.tiers
    drafting.controller.name("Ansel Birch")

    assert_equal "Ansel Birch", window.window.subtitle
  ensure
    window&.window&.close
  end

  def order_at(tab) = MacOS::OrderWindow.new(desk, Office.new, "sample-3").tap { |order| order.form.show_page(tab) }

  # An owner has the app open for weeks, and hundreds of orders meanwhile.
  def test_whatever_somebody_closes_goes
    closed.each do |name, make|
      left = elsewhere { Array.new(3) { Step::WeakRef.new(make.call) } }
      collect

      assert_operator left.count(&:weakref_alive?), :<=, 1, name
    end
  end

  # A text view goes only once the run loop has turned for half a second.
  def collect = 14.times { elsewhere { Step.cf_run_loop_run_in_mode(Step::KCFRunLoopDefaultMode, 0.05, false) } && GC.start }

  # Runs the block in a fiber, whose stack goes with it, so that nothing left there keeps a window.
  def elsewhere(&) = Fiber.new(&).resume

  # What an app of somebody's hears of each, as VoiceOver does.
  def test_the_lists_in_the_columns_and_the_stepper_of_a_date_have_names
    main = @main = MacOS::MainWindow.new(desk, Office.new)
    main.go_to("By Date")
    columns = main.room("By Date").columns
    said = -> { Build.within(columns, Step::NSAccessibilityListRole).map(&:accessibility_label) }

    assert_equal "Years", said.call.first
    columns.select_row(0, in_column: 0)

    assert_equal %w[Years Months], said.call.first(2)
    form = @form = MacOS::OrderForm.new(MacOS::OneOrder.new(desk).tap { |order| order.show("sample-3") })
    picker = find(form.view, Step::NSDatePicker)
    form.view.layout_subtree_if_needed

    assert_equal ["Pickup"], Build.within(picker, Step::NSAccessibilityIncrementorRole).map(&:accessibility_label)
  end

  def find(view, kind) = view.is_a?(kind) ? view : view.subviews.to_a.lazy.filter_map { |one| find(one, kind) }.first

  def test_every_alert_is_made_in_one_file_with_the_app_s_icon
    makers = Dir[File.join(FOLDER, "*.rb")].select { |path| File.read(path).include?("NSAlert.new") }
    app = Step::NSApplication.shared_application
    app.application_icon_image = MacOS::Icon.image
    icons = [app.application_icon_image, MacOS.alert("There is no copy.", "").icon].map { |icon| icon.tiff_representation.then { |tiff| tiff.bytes.read_bytes(tiff.length) } }

    assert_equal ["safekeeping.rb"], makers.map { |path| File.basename(path) }
    assert(icons.reduce(:==), "the alert has another icon")
  end

  # main.rb turns them off. Somebody can leave a question there for hours, and what they choose can
  # be the changes of years.
  def test_ruby_collects_garbage_again_before_the_app_asks_anything
    GC.disable
    MacOS.alert("There is no copy.", "")

    refute GC.enable
  ensure
    GC.enable
  end

  # What asks how to begin a bakery, for somebody who would rather quit.
  def left_at_once(keeper)
    opening = Bakery::Opening.new(Bakery::OpenBakery.new(keeper, sample: nil), presenters: Bakery::Presenters::Mac.new)
    MacOS::Safekeeping.new(opening, ask: ->(_title, _text, *buttons, **) { buttons.index("Quit") })
  end

  def test_ruby_collects_garbage_again_once_the_app_has_opened_though_somebody_opens_a_menu
    app = Step::NSApplication.shared_application
    app.define_singleton_method(:terminate) { |_sender| nil }
    place = Dir.mktmpdir
    keeper = Bakery::Keeper.new(place)
    GC.disable
    MacOS::Opening.new(left_at_once(keeper), MacOS::Forgetful.new).application_did_finish_launching(nil)
    turns = 0
    # As while a menu is open. GC.disable says whether they were off.
    while GC.disable && (turns += 1) < 100
      Step::NSRunLoop.current_run_loop.run_mode(Step::NSEventTrackingRunLoopMode, before_date: Step::NSDate.date_with_time_interval_since_now(0.05))
    end

    assert_operator turns, :<, 100
  ensure
    app&.singleton_class&.remove_method(:terminate)
    GC.enable
    keeper&.close
    FileUtils.rm_rf(place) if place
  end

  def test_a_list_that_is_filled_again_has_the_keyboard_again
    main = @main = MacOS::MainWindow.new(another_desk, Office.new)
    main.go_to("All Orders")
    table = main.room("Orders").table
    main.window.make_first_responder(table)
    main.look_for("no such order")

    refute_equal table, main.window.first_responder
    main.end_search(nil)

    assert_equal table, main.window.first_responder
  end

  # What VoiceOver finds of a list: its name, and its rows.
  def test_voiceover_finds_a_list_with_nothing_in_it_empty
    main = @main = MacOS::MainWindow.new(another_desk, Office.new)
    main.go_to("All Orders")
    main.window.layout_if_needed
    found = lambda do
      Build.within(main.room("Orders").view, Step::NSAccessibilityTableRole).map do |table|
        # Its children are its rows, its columns, and their header.
        [table.accessibility_label, table.accessibility_rows.to_a.size, table.accessibility_children.to_a.size - table.table_columns.count - 1]
      end
    end

    assert_equal [["Orders", 11, 11]], found.call
    main.look_for("no such order")

    assert_predicate main.room("Orders").table, :hidden?
    assert_equal [["Orders", 0, 0]], found.call
    main.end_search(nil)

    assert_equal [["Orders", 11, 11]], found.call
  end

  # AppKit hands a hidden view neither a click nor anything that somebody drags.
  def test_an_order_can_be_dragged_onto_the_table_of_an_empty_oven
    desk = another_desk
    room = MacOS::OvenRoom.new(desk) { |id| desk.house.oven.first.put_in(id) }
    window = @window = Build.window(room, size: Step::CGSize[700, 700])
    window.layout_if_needed
    # What is under the pointer near the foot of the table, beside the words that nothing bakes.
    shown = room.baking.enclosing_scroll_view.content_view
    under = -> { window.content_view.hit_test(window.content_view.superview.convert_point(shown.convert_point(Step::CGPoint[20, shown.bounds.origin.y + shown.bounds.size.height - 5], to_view: nil), from_view: nil)) }

    assert_equal [0, room.baking], [room.baking.number_of_rows, under.call]
    desk.house.oven.first.put_next_in

    assert_equal [1, room.baking], [room.baking.number_of_rows, under.call]
    desk.history.manager.undo

    assert_equal [0, room.baking], [room.baking.number_of_rows, under.call]
    refute_predicate room.baking, :uses_alternating_row_background_colors?
  end

  # Whoever opens it would wait for the rows that don't show yet.
  def test_a_long_recipe_opens_with_the_lines_that_show_and_gets_the_others_after_that
    house = another_desk.house
    controller, form = house.recipe("vanilla")
    extra = Array.new(20) { |place| { name: "Extra #{place}", amount: "2", unit: "lb" } }
    controller.lines(extra)
    controller.look
    lines = @lines = MacOS::RecipeLines.new(form) { nil }

    assert_equal [MacOS::RecipeLines::SHOWN, extra], [lines.rows.size, lines.read]
    50.times { lines.rows.size < 21 && elsewhere { Step.cf_run_loop_run_in_mode(Step::KCFRunLoopDefaultMode, 0.01, false) } }

    assert_equal [21, extra], [lines.rows.size, lines.read.first(20)]
    assert_predicate lines.rows.last, :blank?
  end

  def test_somebody_who_changes_a_long_recipe_at_once_changes_all_of_it
    controller, form = another_desk.house.recipe("vanilla")
    extra = Array.new(20) { |place| { name: "Extra #{place}", amount: "2", unit: "lb" } }
    controller.lines(extra)
    controller.look
    lines = @lines = MacOS::RecipeLines.new(form) { nil }
    lines.rows.first.take_away(nil)

    assert_equal [extra.drop(1), 20], [lines.read.first(19), lines.rows.size]
    assert_predicate lines.rows.last, :blank?
  end

  def test_every_window_is_made_in_one_file
    makers = Dir[File.join(FOLDER, "*.rb")].select { |path| File.read(path).match?(/NSWindow\.(?:alloc|new|window_with)/) }

    assert_equal ["build.rb"], makers.map { |path| File.basename(path) }
    refute_match(/(?<!outlives_closing\()Step::NSWindow\.(?:alloc|new|window_with)/, File.read(makers.first))
  end
end
