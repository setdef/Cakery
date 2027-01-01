# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

# The office on a Mac, driven as a person drives it: with the messages that AppKit
# sends for a click, a key, a drop, or a menu item. Its windows can show.
require_relative "filled_in"
require_relative "looking"
require_relative "pantry_parts"
require_relative "support/windows"
require "minitest/autorun"
require "tmpdir"
require "weakref"
require_relative "support/known_bugs"
require_relative "fake_calendars"
require_relative "fake_cloud"
require_relative "fake_history"
require_relative "fake_index"
require_relative "fake_notifications"
require_relative "../lib/main/core"
require_relative "../lib/main/macos"
require_relative "../lib/devices/spotlight"
require_relative "../lib/screens/macos/search_picture"
require_relative "held_to_signatures"
require_relative "own_app"
require_relative "sharing_device"
require_relative "nothing_unheard"
require_relative "on_record"
require_relative "bakery_parts"
require_relative "order_parts"

HeldToSignatures.watch(Bakery::ViewModels)

# What AppKit hands to whatever something is dropped on.
class Dragging < Step::NSObject
  attr_reader :dragging_pasteboard

  def self.of(*writers) = new.tap { |dragging| dragging.put(writers) }

  def put(writers)
    @dragging_pasteboard = Step::NSPasteboard.pasteboard_with_unique_name
    @dragging_pasteboard.write_objects(writers)
  end
end

# Says which window has the keyboard, which AppKit does only for an app that is active. So
# AppKit takes a command the way that it takes one in front of somebody.
class FrontApp < Step::NSApplication
  attr_accessor :front

  def key_window = front
  def main_window = front

  # To quit would end the tests, and with 0, as if all were well.
  def terminate(_sender) = @quit = true
  # Whether the app quit since the last look.
  def quit? = @quit.tap { @quit = nil }
end

# What the office makes ahead waits until nobody has touched the Mac for a while, which a test
# can't count on. So each test that leaves some to be made has it made as it ends.
module MadeAhead
  STARTED = []

  def get_ready
    STARTED << self
    super
  end

  # At once, which a test has no other way to ask for. An Ahead that was let go of has no timer.
  def self.finish
    STARTED.uniq.each do |ahead|
      next unless ahead.instance_variable_get(:@timer).valid?

      nil while ahead.send(:make_one)
      ahead.let_go
    end
    STARTED.clear
  end
end
Bakery::MacOS::Ahead.prepend(MadeAhead)

class MacOSTest < Minitest::Test
  APP = FrontApp.shared_application
  MacOS = Bakery::MacOS
  MacOS::Office.dress(APP)

  def setup
    @clock = FakeClock.new(Time.now)
    @office = office_of(Bakery::Sample.records(clock: @clock), ask: ->(*) { 1 })
    @office.set_up
    APP.delegate = @office
    # Each act is an undo of its own, as it is in an app that runs.
    @office.desk.history.manager.groups_by_event = false
    @office.desk.history.manager.begin_undo_grouping
  end

  def teardown
    MadeAhead.finish
    @office.status_item.remove

    refute APP.quit?, "the app quit by itself"
  end

  # An office for a bakery that nothing keeps. `records` is what its tests look at then.
  def office_of(records, memory = MacOS::Forgetful.new, **)
    @records = records
    history = Bakery::UndoHistory.new
    MacOS::Office.new(Bakery::House.new(records, history:, presenters: Bakery::Presenters::Mac.new), history, memory, **)
  end

  attr_reader :records

  def desk = @office.desk
  # What somebody fills in in a window for a new order.
  def filled(window) = FilledIn.new(window.instance_variable_get(:@drafting).filling)
  def main = @office.main_window

  # A room, once somebody has gone in.
  def room(name)
    main.go_to(name)
    main.room(name)
  end

  def orders = main.room("Orders")
  # The selected order, as the book has it, and whoever changes one behind the screens.
  def order = desk.selected && OnRecord.order(records, desk.selected)
  def edit(id = desk.selected) = OrderParts::OneOrder.new(records, id, history: desk.history)

  # Ends the act, and starts another.
  def end_act
    desk.history.manager.end_undo_grouping
    desk.history.manager.begin_undo_grouping
  end

  def undo
    desk.history.manager.end_undo_grouping
    desk.history.manager.undo
    desk.history.manager.begin_undo_grouping
  end

  # The first view of a class below a view, which has something in common with the block.
  def find(view, kind, &) = all(view, kind).then { |found| block_given? ? found.find(&) : found.first }
  def all(view, kind) = [*(view if view.is_a?(kind)), *view.subviews.to_a.flat_map { |below| all(below, kind) }]

  # The bakery is somebody else's from now on, who lets this person only look, or change it again.
  def may_change(may)
    records.instance_variable_get(:@book).may_change = may
    records.read_again
  end

  # Uses a control, as a person does once it has the value that they gave it.
  def use(control) = control.send_action(control.action, to: control.target)

  def form(tab, form = main.form)
    page = form.tabs.child_view_controllers.to_a.index { |one| one.title == tab }
    form.tabs.selected_tab_view_item_index = page
    form.tabs.child_view_controllers.object_at_index(page).view
  end

  # An order in a window of its own.
  def open(number)
    @office.open_window("sample-#{number}")
    @office.order_windows.last
  end

  def item(menu, action) = APP.main_menu.item_with_title(menu).submenu.item_array.to_a.find { |one| one.action == action }

  # Chooses a menu item, for the window that answers it or else the office.
  def choose(menu, action, window = main)
    item = item(menu, action)
    target = [window, @office].find { |one| one.responds_to_selector(action) }

    assert target.validate_menu_item(item), "#{item.title} is off"
    target.perform_selector(action, with_object: item)
  end

  def test_the_table_shows_the_orders_of_the_part_that_somebody_chose
    assert_equal 11, orders.table.number_of_rows
    main.go_to("Today")

    assert_equal 4, orders.table.number_of_rows
    assert_equal "Today", main.window.subtitle
  end

  def test_the_selected_order_is_the_same_everywhere
    room("Week")
    main.go_to("This Week")
    orders.table.select_row_indexes(Step::NSIndexSet.index_set_with_index(2), by_extending_selection: false)

    assert_equal "Tobias Marsh", order.customer.name
    assert_equal order.number, OnRecord.order(records, Looking.at(desk.house.plan).lines.fetch(room("Week").table.selected_row).id).number
    assert_equal "Tobias Marsh", find(form("Customer"), Step::NSComboBox).string_value
  end

  def test_a_room_that_nobody_is_in_shows_what_happened_meanwhile
    flour = -> { cell(shelf("Flour").table, "shelf").text_field.string_value }
    before = flour.call
    main.go_to("This Week")
    PantryParts.stock(records, history: desk.history).restock("Flour", 5)

    refute_equal before, flour.call
    edit("sample-1").advance
    main.go_to("Today")
    orders.table.choose("sample-1")

    assert_equal "Handed Over", cell(orders.table, "stage").text_field.string_value
  end

  # What the cells of a table's first rows say, by the names of the columns.
  def says(table, *columns)
    Array.new([table.number_of_rows, 3].min) { |row| columns.map { |name| table.view_at_column(table.column_with_identifier(name), row:, make_if_necessary: true).text_field.string_value } }
  end

  # AppKit would make each cell anew, which takes too long with a screen full of them.
  def test_a_change_leaves_the_cells_of_a_list_and_writes_what_is_new_in_them
    table = orders.table
    main.window.content_view.layout_subtree_if_needed
    cells = -> { %w[customer price].map { |name| table.view_at_column(table.column_with_identifier(name), row: 2, make_if_necessary: true) } }
    before = cells.call
    price = before.last.text_field.string_value
    edit("sample-3").change_cake(tiers: 3)

    assert_equal(before, cells.call)
    refute_equal price, before.last.text_field.string_value
    assert_equal desk.found.lines.fetch(2).price, before.last.text_field.string_value
  end

  def test_a_list_says_the_same_as_the_orders_in_it_however_it_got_them
    table = orders.table
    main.window.content_view.layout_subtree_if_needed
    lines = -> { desk.found.lines.first(3).map { |line| [line.customer, line.cake, line.paid? ? "✓" : ""] } }
    [-> { main.go_to("Today") }, -> { main.go_to("Unpaid") }, -> { main.look_for("o") }, -> { main.look_for("imogen") }, -> { main.look_for("") }, -> { edit("sample-1").cancel(fee: 0) }, -> { undo }, -> { edit("sample-2").change_customer(name: "Zora") },
     -> { table.sort_descriptors = [Step::NSSortDescriptor.sort_descriptor_with_key("customer", ascending: false)] }].each do |act|
      says(table, "customer")
      act.call

      assert_equal lines.call, says(table, "customer", "cake", "paid")
    end
  end

  def test_another_tier_changes_the_price_and_the_pantry
    desk.select("sample-3")
    price = order.price
    flour = records.shelves.pantry.left("Flour")
    stepper = find(form("Cake"), Step::NSStepper)
    stepper.integer_value = 2
    use(stepper)

    assert_equal 2, order.cake.tiers
    assert_equal "2", find(form("Cake"), Step::NSTextField, &:editable?).string_value
    assert_operator order.price, :>, price
    assert_operator records.shelves.pantry.left("Flour"), :<, flour
    undo

    assert_equal 1, order.cake.tiers
  end

  def test_each_control_of_a_cake_changes_it
    desk.select("sample-3")
    cake = form("Cake")
    find(cake, Step::NSComboBox).then { |shape| (shape.string_value = "hexagon") && use(shape) }
    find(cake, MacOS::SizesField).then { |sizes| (sizes.string_value = "8 x 10") && use(sizes) }
    find(cake, Step::NSTokenField).then { |tokens| (tokens.object_value = %w[Lemon Gravel]) && use(tokens) }
    find(cake, Step::NSColorWell).then { |well| (well.color = Step::NSColor.color_with_srgb_red(0, green: 0, blue: 1, alpha: 1)) && use(well) }
    find(cake, Step::NSSlider).then { |slider| (slider.integer_value = 4) && use(slider) }
    all(cake, Step::NSPopUpButton).find { |fonts| fonts.title == "Marker Felt" }.then { |fonts| fonts.select_item_with_title("Helvetica Neue") || use(fonts) }

    assert_equal ["Hexagon", ["Lemon"], "#0000ff", 4, "Helvetica Neue"], order.cake.then { |changed| [changed.shape, changed.flavors, changed.icing.to_s, changed.piping, changed.font] }
    sizes = find(cake, MacOS::SizesField)
    (sizes.string_value = "large") && use(sizes)

    assert_equal ["8 × 10", "8 × 10"], [sizes.string_value, Bakery::Size.write(order.cake.sizes)]
  end

  def test_an_allergy_shows_a_warning
    desk.select("sample-3")
    allergies = find(form("Customer"), Step::NSTokenField)
    allergies.object_value = %w[dairy Kiwi]
    use(allergies)

    assert_equal %w[Milk Kiwi], order.customer.allergies
    assert_equal %w[Milk Kiwi], allergies.object_value.to_a.map(&:to_s)
    assert find(main.form.view, Step::NSTextField) { |label| label.string_value.include?("allergic to milk") }
  end

  # A new order for a cake with milk in it, with somebody at work in the field for allergies. Gives the
  # window and the field's editor.
  def at_the_allergies
    window = new_order
    filled(window).name = "Ansel Birch"
    allergies = find(form("Customer", window.form), Step::NSTokenField)
    window.window.make_first_responder(allergies)
    [window, allergies.current_editor]
  end

  MILK = "Ansel Birch is allergic to milk, which this cake contains."

  def test_the_warning_of_an_allergy_shows_as_soon_as_the_word_stands_there
    window, typing = at_the_allergies
    typing.insert_text("milk")
    typing.insert_newline(nil)
    turn_until { filled(window).warnings.any? }

    assert_equal ["Milk"], filled(window).allergies.chosen
    assert_includes said(window.form.view), MILK
    typing.insert_text("eg")
    filled(window).phone = "555-0142"

    assert_equal %w[Milk eg], find(form("Customer", window.form), Step::NSTokenField).object_value.to_a.map(&:to_s)
    window.window.close
  end

  def test_nobody_takes_an_order_by_a_key_before_they_could_see_its_warning
    window, typing = at_the_allergies
    typing.insert_text("milk")
    why = "The order waits for you to read this. Choose Take Order again to go on."

    assert_equal "Above the tabs: #{MILK} #{why}", heard { window.advance_order(nil) }.last
    assert_equal [[window], 11], [@office.new_orders, records.orders.all.size]
    assert_empty [MILK, why] - said(window.form.view)
    window.advance_order(nil)

    assert_equal [[], 12, ["Milk"]], [@office.new_orders, records.orders.all.size, order.customer.allergies]
  end

  def test_whoever_closes_a_new_order_reads_a_warning_before_they_can_take_it
    window, typing = at_the_allergies
    typing.insert_text("milk")

    refute window.window_should_close(nil)
    asked = window.window.attached_sheet

    assert(said(asked.content_view).any? { |words| words.include?(MILK) })
    window.window.end_sheet(asked)
    window.window.close
  end

  # Has the block's changes heard, as VoiceOver says them.
  def heard
    said = []
    MacOS.singleton_class.alias_method(:announce_for_real, :announce)
    MacOS.define_singleton_method(:announce) { |words| said << words }
    yield
    said
  ensure
    MacOS.singleton_class.alias_method(:announce, :announce_for_real)
  end

  def test_one_more_tier_of_a_cake_that_was_baked_says_at_once_that_it_has_to_be_baked_anew
    desk.select(records.orders.all.find { |order| order.stage == Bakery::Stage::DECORATING }.id)
    anew = "The cake has to be baked anew, since the order changed after the first one went into the oven. The ingredients of the first cake are used up."
    shown = -> { all(main.form.view, Step::NSTextField).map { |label| label.string_value.to_s }.include?(anew) }

    refute shown.call
    said = heard do
      find(form("Cake"), Step::NSStepper).then { |stepper| (stepper.integer_value += 1) && use(stepper) }
    end

    assert_equal [true, ["Above the tabs: #{anew}"]], [shown.call, said]
    undo

    refute shown.call
  end

  def test_the_message_can_be_typed_on_the_cake
    window = open(3)
    window.window.make_first_responder(window.cake)
    3.times { window.cake.delete_backward(nil) }
    window.cake.insert_text("got!")
    window.cake.insert_newline(nil)

    assert_equal "Sorry I Forgot!", window.order.line.look.message
    window.window.make_first_responder(window.cake)
    window.cake.insert_text(" Again")
    window.cake.cancel_operation(nil)

    assert_equal "Sorry I Forgot!", window.order.line.look.message
  end

  # The field of the message for order 3, with somebody at work in it, and some letters selected.
  def write_message(from, size)
    @window = open(3)
    form("Cake", @window.form)
    field = find(@window.form.view, MacOS::MessageField)
    @window.window.make_first_responder(field)
    field.current_editor.tap { |editor| editor.selected_range = Step::NSRange[from, size] }
  end

  def looks = OnRecord.order(records, 3).cake.lettering.pieces.map { |piece| [piece.words, piece.look.to_field] }

  # What the font panel hands on, for a font that somebody chose there.
  Panel = Data.define(:chosen) do
    def convert_font(font) = chosen.call(font)
  end

  def test_words_of_the_message_get_a_color_a_size_and_a_style
    editor = write_message(8, 6)
    editor.make_bold(nil)
    Step::NSColorPanel.shared_color_panel.color = Step::NSColor.color_with_srgb_red(1, green: 0, blue: 0, alpha: 1)
    editor.change_color(Step::NSColorPanel.shared_color_panel)
    editor.change_font(Panel.new(->(font) { font.font_with_size(27.0) }))

    assert_equal [["Sorry I ", {}], ["Forgot", { "color" => [1.0, 0.0, 0.0], "size" => 1.5, "style" => ["bold"] }]], looks
    assert_equal [8, 6], editor.selected_range.then { |range| [range.location, range.length] }
    assert_in_delta 1.0, editor.text_storage.attributes_at_index(9, effective_range: nil)[Step::NSForegroundColorAttributeName].red_component
    editor.make_bold(nil)

    assert_equal [{ "color" => [1.0, 0.0, 0.0], "size" => 1.5 }], looks.map(&:last).reject(&:empty?)
    undo

    assert_equal [["Sorry I Forgot", {}]], looks
  end

  # It shows on the cake too, and what somebody typed isn't lost by it.
  def test_a_look_goes_on_what_somebody_is_still_typing
    editor = write_message(14, 0)
    editor.insert_text(" It", replacement_range: Step::NSRange[14, 0])
    editor.selected_range = Step::NSRange[15, 2]
    editor.underline(nil)
    editor.selected_range = Step::NSRange[17, 0]
    editor.insert_text("!", replacement_range: Step::NSRange[17, 0])
    @window.window.make_first_responder(nil)

    assert_equal [["Sorry I Forgot ", {}], ["It!", { "style" => ["underline"] }]], looks
    assert_equal ["Sorry I Forgot ", "It!"], @window.cake.cake.pieces.map(&:words)
  end

  # The letters for a dark cake are white, and so is a field.
  def test_the_letters_in_the_field_show_on_the_color_of_the_icing
    editor = write_message(0, 0)
    look = editor.text_storage.attributes_at_index(0, effective_range: nil)
    ink, icing = [Step::NSForegroundColorAttributeName, Step::NSBackgroundColorAttributeName].map { |name| look[name].red_component }

    assert_operator (ink - icing).abs, :>, 0.4
  end

  # Elsewhere, Command-B puts the next cake into the oven.
  def test_command_b_is_for_the_letters_while_somebody_writes
    editor = write_message(0, 5)
    press = Step::NSEvent.key_event_with_type(Step::NSEventTypeKeyDown, location: Step::CGPoint[0, 0], modifier_flags: Step::NSEventModifierFlagCommand, timestamp: 0, window_number: @window.window.window_number,
                                                                        context: nil, characters: "b", characters_ignoring_modifiers: "b", is_a_repeat: false, key_code: 11)

    assert @window.window.perform_key_equivalent(press)
    assert_equal [["Sorry", { "style" => ["bold"] }], [" I Forgot", {}]], looks
    @window.window.make_first_responder(nil)

    refute editor.perform_key_equivalent(press)
  end

  def test_another_family_of_fonts_is_for_the_whole_message
    editor = write_message(0, 5)
    editor.change_font(Panel.new(->(font) { Step::NSFontManager.shared_font_manager.convert_font(font, to_family: "Helvetica Neue") }))

    assert_equal ["Helvetica Neue", [["Sorry I Forgot", {}]]], [OnRecord.order(records, 3).cake.font, looks]
  end

  def test_the_panel_offers_only_what_can_be_piped
    modes = write_message(0, 5).valid_modes_for_font_panel(nil)

    refute modes.anybits?(Step::NSFontPanelModeMaskStrikethroughEffect | Step::NSFontPanelModeMaskShadowEffect | Step::NSFontPanelModeMaskDocumentColorEffect)
    assert modes.allbits?(Step::NSFontPanelModeMaskFace | Step::NSFontPanelModeMaskSize | Step::NSFontPanelModeMaskUnderlineEffect)
  end

  def test_a_color_that_is_dropped_on_the_cake_is_its_icing
    cake = open(3).cake
    red = Step::NSColor.color_with_srgb_red(1, green: 0, blue: 0, alpha: 1)

    assert cake.perform_drag_operation(Dragging.of(red))
    assert_equal "#ff0000", OnRecord.order(records, 3).cake.icing.to_s
  end

  def test_a_click_on_a_header_sorts_the_orders_the_first_time_too
    table = orders.table
    before = desk.found.lines.map(&:id)
    table.sort_descriptors = [table.table_column_with_identifier("customer").sort_descriptor_prototype]

    refute_equal before, desk.found.lines.map(&:id)
    assert_equal desk.found.lines.map(&:customer).sort, desk.found.lines.map(&:customer)
  end

  def test_the_search_by_rules_and_by_text
    orders.show_rules(true)

    assert_equal 3, orders.table.number_of_rows
    orders.rules.object_value = Step::NSPredicate.predicate_with_format("customer CONTAINS[c] 'vale' OR stage == 'Ready'")
    orders.search(nil)

    assert_equal 3, orders.table.number_of_rows
    orders.show_rules(false)
    desk.find.look_for("vale")
    desk.tell(:search)

    assert_equal 2, orders.table.number_of_rows
  end

  def test_an_order_that_is_dropped_on_the_oven_bakes
    drag = Dragging.of(MacOS::Carrying.pick_up(Looking.at(desk.house.order(OnRecord.order(records, 3).id)).line))
    sidebar = main.sidebar

    assert_equal Step::NSDragOperationMove, sidebar.outline_view(sidebar.outline, validate_drop: drag, proposed_item: "Oven", proposed_child_index: -1)
    assert_equal Step::NSDragOperationNone, sidebar.outline_view(sidebar.outline, validate_drop: drag, proposed_item: "Pantry", proposed_child_index: -1)
    sidebar.outline_view(sidebar.outline, accept_drop: drag, item: "Oven", child_index: -1)

    assert_equal 1, room("Oven").baking.number_of_rows
    assert_includes Dragging.of(MacOS::Carrying.pick_up(Looking.at(desk.house.order(OnRecord.order(records, 3).id)).line)).dragging_pasteboard.string_for_type(Step::NSPasteboardTypeString), "Tobias Marsh"
  end

  def test_an_order_that_is_dropped_on_a_day_is_picked_up_then
    week = room("Week")
    thursday = Step::NSIndexPath.index_path_for_item(3, in_section: 0)
    week.collection_view(week.days, accept_drop: Dragging.of(MacOS::Carrying.pick_up(Looking.at(desk.house.order(OnRecord.order(records, 3).id)).line)), index_path: thursday, drop_operation: Step::NSCollectionViewDropOn)

    assert_equal [records.clock.today + 3, 14], OnRecord.order(records, 3).pickup.then { |pickup| [pickup.to_date, pickup.hour] }
  end

  def test_a_showpiece_that_is_dropped_on_the_orders_is_ordered
    drag = Dragging.of(MacOS::Carrying.pick_up_cake("sample-5"))
    main.sidebar.outline_view(main.sidebar.outline, accept_drop: drag, item: "Today", child_index: -1)

    assert_equal 4, filled(@office.new_orders.last).tiers
  end

  def test_the_menu_of_an_order_moves_it_on_and_says_how
    desk.select("sample-3")
    choose("Order", "advanceOrder:")

    assert_equal "Baking", order.stage.name
    assert main.validate_menu_item(item("Order", "advanceOrder:"))
    assert_equal "Take out of Oven", item("Order", "advanceOrder:").title
    desk.select(nil)

    refute main.validate_menu_item(item("Order", "advanceOrder:"))
  end

  def test_canceling_an_order_asks_nothing_and_undoing_it_shows_it
    desk.select("sample-3")
    choose("Order", "cancelOrder:")

    refute OnRecord.stands?(records, 3)
    desk.select(nil)
    undo

    assert_equal 3, order.number
  end

  def test_an_order_has_the_same_menu_wherever_it_shows
    main.go_to("This Week")
    tables = [orders.table, room("Week").table, room("Oven").baking, room("Oven").waiting]

    tables.each { |table| assert_equal MacOS::Menus.presenter.order.items.map { |item| item&.title.to_s }, table.menu.item_array.to_a.map(&:title) }
  end

  def test_two_orders_are_open_beside_each_other_and_a_command_is_for_its_window
    desk.select("sample-3")
    one = open(7)
    other = open(8)
    choose("Order", "togglePaid:", other)

    assert_equal ["Lucian Thorn", "Beatrix Holloway"], [one, other].map { |window| window.window.title }
    assert_equal [true, false], [OnRecord.order(records, 8).paid, OnRecord.order(records, 3).paid]
    open(7)

    assert_equal 2, @office.order_windows.size
    one.at_hand.first.cancel

    assert_match(/\ACanceled, /, one.window.subtitle)
    assert_equal "Reinstate Order", item("Order", "cancelOrder:").tap { |item| one.validate_menu_item(item) }.title
  end

  # AppKit says which window has the keyboard only of an app that is in front, so FrontApp is told.
  def test_the_menu_of_an_order_is_for_that_one_while_another_window_is_in_front
    desk.select("sample-3")
    APP.front = open(8).window
    window = main.window
    window.define_singleton_method(:make_key_window) { APP.front = self }
    main.window.make_first_responder(orders.table)
    main.window.content_view.layout_subtree_if_needed
    row = orders.table.rect_of_row(orders.table.selected_row)
    at = orders.table.convert_point(Step::CGPoint[row.origin.x + 30, row.origin.y + 5], to_view: nil)
    orders.table.menu_for_event(Step::NSEvent.mouse_event_with_type(Step::NSEventTypeRightMouseDown, location: at, modifier_flags: 0, timestamp: 0, window_number: window.window_number, context: nil, event_number: 0, click_count: 1, pressure: 1.0))
    APP.send_action("togglePaid:", to: nil, from: nil)

    assert_equal [true, false], [3, 8].map { |number| OnRecord.order(records, number).paid }
  ensure
    window&.singleton_class&.remove_method(:make_key_window)
  end

  # The list of the orders that take an ingredient, in a window that stays, with the keyboard in it.
  def kept(ingredient)
    shelf(ingredient).keep_takers(nil)
    @office.takers.last.tap do |list|
      APP.front = list.window
      list.window.make_first_responder(list.table)
    end
  end

  def test_the_orders_that_take_an_ingredient_stay_in_view_for_whoever_asks_by_the_menu
    APP.front = main.window
    shelf("Lemons")
    main.window.make_first_responder(main.sidebar.outline)

    assert_includes enabled("Kitchen"), "Keep Orders That Take It in View"
    list = kept("Lemons")

    assert_equal ["Lemons", "Orders That Take Lemons", [["Imogen Vale", "6"], ["Lucian Thorn", "4"]]], [list.window.title, list.window.accessibility_label, says(list.table, "customer", "amount")]
    assert_predicate list.window, :visible?
    shelf("Lemons").show_takers(nil)

    assert_equal [list], @office.takers
    refute_equal list.window.frame.origin.to_h, kept("Flour").window.frame.origin.to_h
    list.window.perform_close(nil)

    assert_equal ["Flour"], @office.takers.map(&:title)
  ensure
    @office.takers.dup.each(&:close)
  end

  # What is selected in the office isn't what somebody means there.
  def test_a_command_in_the_list_of_an_ingredient_is_for_the_order_that_is_selected_there
    desk.select("sample-3")
    list = kept("Lemons")

    assert_empty enabled("Order")
    list.table.choose("sample-7")

    assert_includes enabled("Order"), "Mark as Not Paid"
    assert_includes enabled("Edit"), "Copy"
    APP.send_action("togglePaid:", to: nil, from: nil)

    assert_equal [false, false], [7, 3].map { |number| OnRecord.order(records, number).paid }
    list.table.open_chosen(nil)

    assert_equal %w[sample-7], @office.order_windows.map(&:id)
    assert_equal MacOS::Menus.presenter.order.items.map { |item| item&.title.to_s }, list.table.menu.item_array.to_a.map(&:title)
    APP.front = list.window
    end_act
    APP.send_action("cancelOrder:", to: nil, from: nil)

    assert_equal [["Imogen Vale"]], says(list.table, "customer")
    assert_empty enabled("Order")
  ensure
    @office.takers.dup.each(&:close)
  end

  def test_the_list_of_an_ingredient_follows_the_bakery_until_the_ingredient_is_gone
    list = kept("Lemons")
    form = FilledIn.new(desk.house.ingredient(list.id))
    form.name = "Amalfi Lemons"
    form.write_down

    assert_equal ["Amalfi Lemons", "Orders That Take Amalfi Lemons"], [list.window.title, list.table.accessibility_label]
    window = list.window
    records.write("Later", { ["ingredient", list.id] => { "here" => nil } })

    refute_predicate window, :visible?
    assert_empty @office.takers
  end

  def test_the_lists_of_ingredients_are_there_again_the_next_time
    memory = MacOS::Forgetful.new
    memory["takers open"] = ["lemons", "no such ingredient"]
    office = office_of(Bakery::Sample.records(clock: @clock), memory)
    office.set_up
    office.show

    assert_equal [%w[lemons], true], [office.takers.map(&:id), office.takers.first.kept?]
    office.takers.first.window.perform_close(nil)

    assert_empty memory["takers open"]
  ensure
    office&.status_item&.remove
    office&.main_window&.window&.close
  end

  # Whoever leaves the field that shows the tiers hasn't changed them.
  def test_the_tiers_that_somebody_steps_to_stay_when_they_leave_the_field_beside
    desk.select("sample-3")
    tiers = find(form("Cake"), Step::NSTextField, &:editable?)
    main.window.make_first_responder(tiers)
    find(form("Cake"), Step::NSStepper).then { |stepper| (stepper.integer_value = 3) && use(stepper) }

    assert_equal "3", tiers.string_value
    main.window.make_first_responder(nil)

    assert_equal 3, order.cake.tiers
  end

  # The window that somebody fills in an order in.
  def new_order(from = "File", action = "newOrder:")
    choose(from, action)
    @office.new_orders.last
  end

  def test_a_new_order_is_in_the_book_once_somebody_takes_it
    window = new_order
    window.advance_order(nil)

    assert_equal [window], @office.new_orders
    find(form("Customer", window.form), Step::NSComboBox).then { |name| (name.string_value = "Ansel Birch") && use(name) }
    find(form("Cake", window.form), Step::NSStepper).then { |tiers| (tiers.integer_value = 2) && use(tiers) }

    assert_equal 11, records.orders.all.size
    choose("Order", "advanceOrder:", window)

    assert_equal ["Ansel Birch", 2, []], [order.customer.name, order.cake.tiers, @office.new_orders]
    undo

    assert_equal 11, records.orders.all.size
  end

  # An office whose bakery has lost its flavors with a damaged part of its file, or is a guest's that has
  # yet to arrive. `asked` gets each question, and `answers` has the place of each answer.
  def without_flavors(asked = [], answers = [], bakery: Bakery::Sample.records(clock: @clock))
    @office.status_item.remove
    bakery.write("Drop Flavor", bakery.flavors.all.to_h { |flavor| [["flavor", flavor.id], { "here" => nil }] })
    @office = office_of(bakery, ask: ->(title, _text, *buttons) { (asked << [title, *buttons]) && answers.shift })
    @office.set_up
    APP.delegate = @office
    @office.desk.history.manager.groups_by_event = false
    @office.desk.history.manager.begin_undo_grouping
  end

  def test_an_office_without_a_flavor_shows_every_room_and_says_what_a_cake_needs
    needs = ["A Cake Needs a Flavor", "New Flavor…", "Put Back", "Cancel"]
    [BakeryParts.empty, Bakery::Sample.records(clock: @clock)].each do |bakery|
      asked = []
      without_flavors(asked, [2, 2, 0, 1], bakery:)
      nil while @office.instance_variable_get(:@ahead).send(:make_one)
      main.rooms.each_key { |name| room(name).view.display_if_needed }
      choose("File", "newOrder:")
      room("Showpieces").new_showpiece(nil)

      assert_equal [[needs, needs], []], [asked, @office.new_orders]
      choose("File", "newOrder:")

      assert room("Recipes").sheet
      choose("File", "newOrder:")

      assert_equal 1, @office.new_orders.size
      @office.new_orders.first.window.close
    end
  end

  # What iCloud has of a bakery, until a test says that all of it is here.
  class ComingBakery
    def initialize = @to_come = true
    def standing = Bakery::Sharing::Standing.new(kind: @to_come ? :arriving : :shared, waiting: 0, stuck: 0, orders: 0, to_come: @to_come)
    def watch(&heard) = (@heard ||= []) << heard

    def arrive
      @to_come = false
      @heard.each { |heard| heard.call(standing) }
    end
  end

  def test_nobody_is_offered_to_add_what_is_on_its_way_from_icloud
    @office.status_item.remove
    @records = BakeryParts.empty
    asked = []
    history = Bakery::UndoHistory.new
    share = BakeryParts.share(records, coming = ComingBakery.new)
    @office = MacOS::Office.new(Bakery::House.new(records, history:, share:, presenters: Bakery::Presenters::Mac.new), history, MacOS::Forgetful.new, ask: ->(title, _text, *buttons) { (asked << [title, *buttons]) && 0 })
    @office.set_up
    APP.delegate = @office
    @office.new_order(nil)
    offered = lambda do
      %w[Recipes Pantry].map do |name|
        view = room(name).view
        [said(view).include?("On Its Way from iCloud"), all(view, Step::NSButton).reject(&:hidden_or_has_hidden_ancestor?).select(&:enabled?).map { |button| button.title.to_s } & ["New Flavor…", "New Ingredient…", "Put Back"]]
      end
    end

    assert_equal [["A Cake Needs a Flavor", "OK"]], asked
    assert_equal [[true, []]] * 2, offered.call
    coming.arrive

    assert_equal [[false, ["New Flavor…", "Put Back"]], [false, ["New Ingredient…", "Put Back"]]], offered.call.map { |shown, buttons| [shown, buttons.uniq] }
  end

  def test_a_showpiece_can_be_ordered_without_another_flavor
    without_flavors
    @office.order_showpiece(records.showpieces.all.first.id)

    assert_equal records.showpieces.all.first.cake.flavors, filled(@office.new_orders.first).flavors.chosen
    @office.new_orders.first.window.close
  end

  def test_an_order_that_nobody_takes_leaves_nothing_behind
    window = new_order

    assert window.window_should_close(nil)
    filled(window).name = "Ansel Birch"

    refute window.window_should_close(nil)
    assert_equal Step::NSTerminateNow, @office.application_should_terminate(nil)
    window.window_will_return_undo_manager(nil).undo

    refute filled(window).changed
    window.window.close

    assert_equal [[], 11], [@office.new_orders, records.orders.all.size]
  end

  def test_one_like_another_has_its_cake_and_a_message_of_its_own
    desk.select("sample-8")
    window = new_order("Order", "orderOneLikeThis:")

    assert_equal ["Square", ""], [filled(window).shape, filled(window).message]
  end

  # Every Command in the menu bar, those of the menus in a menu too.
  def commands(menus = MacOS::Menus.presenter.bar(MacOS::Sidebar::ROOMS)) = menus.compact.flat_map { |item| item.respond_to?(:items) ? commands(item.items) : [item] }

  def test_every_command_of_the_menus_is_answered
    answering = [main, open(3), @office, room("Pantry"), room("Recipes"), room("Customers"), room("Showpieces"), APP, main.window, MacOS::MessageEditor.new, main.window.content_view_controller, MacOS::HelpPanel.for(nil)]
    actions = commands.map(&:act)

    assert_operator actions.size, :>, 50
    assert_empty(actions.reject { |action| answering.any? { |one| one.responds_to_selector(action) } })
  end

  # What is on in the menu bar, by its title.
  def enabled(menu)
    menu = APP.main_menu.item_with_title(menu).submenu
    menu.update
    menu.item_array.to_a.reject(&:separator_item?).select(&:enabled?).map(&:title)
  end

  def test_a_command_is_for_the_window_in_front
    desk.select("sample-3")
    APP.front = main.window
    main.window.make_first_responder(orders.table)

    assert_equal ["Open", "Put in Oven", "Mark as Paid", "Order One Like This", "Add to Showpieces…", "Cancel Order"], enabled("Order")
    assert_includes enabled("Edit"), "Copy"
    APP.front = open(8).window
    APP.send_action("togglePaid:", to: nil, from: nil)

    assert_equal [false, true], [3, 8].map { |number| OnRecord.order(records, number).paid }
  end

  def test_a_command_reaches_the_room_that_shows_from_the_sidebar
    APP.front = main.window
    room("Pantry").table.choose(records.shelves.pantry["Lemons"].id)
    main.window.make_first_responder(main.sidebar.outline)

    assert_includes enabled("Kitchen"), "Count Shelf…"
    main.go_to("Week")

    refute_includes enabled("Kitchen"), "Count Shelf…"
  end

  def test_the_window_of_an_order_leads_to_the_rooms
    APP.front = open(8).window

    assert_includes enabled("View"), "Pantry"
    APP.send_action("goToRoom:", to: nil, from: APP.main_menu.item_with_title("View").submenu.item_with_title("Pantry"))

    assert_equal "Pantry", main.window.subtitle
  end

  def test_nothing_begins_while_a_panel_waits_for_an_answer
    copy = item("File", "makeCopy:")

    assert @office.validate_menu_item(copy)
    APP.define_singleton_method(:modal_window) { @front }
    APP.front = main.window

    refute @office.validate_menu_item(copy)
  ensure
    APP.singleton_class.remove_method(:modal_window)
  end

  def test_a_pickup_goes_to_the_calendar_app_of_the_mac
    customer = Bakery::Customer.new(name: "Ansel Birch", phone: "555-0199")
    id = OrderParts.take(records, history: desk.history).call(customer:, pickup: @clock.call + 86_400, allergy_free: true).then { |key| OnRecord.order(records, key).id }
    Dir.mktmpdir do |folder|
      handed = []
      @office.pickup_file = MacOS::PickupFile.new(open: ->(path) { handed << File.read(path) }, folder:)
      @office.open_window(id)
      choose("Order", "addToCalendar:", @office.order_windows.last)

      assert_equal 1, handed.size
      assert_includes handed.first, "SUMMARY:Pickup: "
    end
  end

  def test_the_owner_chooses_the_calendar_for_all_pickups_in_the_settings
    calendars = FakeCalendars.new
    pickups = Bakery::KeepPickups.new(calendars, Bakery::Presenters::ElsewherePresenter.new)
    @office.status_item.remove
    history = Bakery::UndoHistory.new
    @office = MacOS::Office.new(Bakery::House.new(records, history:, pickups:, presenters: Bakery::Presenters::Mac.new), history, MacOS::Forgetful.new, ask: ->(*) { 1 })
    @office.set_up
    pickups.about(records)
    calendars.run
    pane = @office.settings.calendar

    refute_predicate pane.calendars, :enabled?
    pane.switch.state = Step::NSControlStateValueOn
    use(pane.switch)

    assert_predicate pane.calendars, :enabled?
    pane.calendars.select_item_at_index(2)
    use(pane.calendars)
    calendars.run

    assert_equal [true, "work", "Work (iCloud)"], [pickups.on?, pickups.calendar.id, pane.calendars.title_of_selected_item.to_s]
  end

  def test_whoever_refuses_the_calendars_reads_where_to_allow_them
    calendars = FakeCalendars.new(standing: :unasked)
    calendars.says = :refused
    pickups = Bakery::KeepPickups.new(calendars, Bakery::Presenters::ElsewherePresenter.new)
    @office.status_item.remove
    history = Bakery::UndoHistory.new
    @office = MacOS::Office.new(Bakery::House.new(records, history:, pickups:, presenters: Bakery::Presenters::Mac.new), history, MacOS::Forgetful.new, ask: ->(*) { 1 })
    @office.set_up
    pickups.about(records)
    calendars.run
    pane = @office.settings.calendar
    pane.switch.state = Step::NSControlStateValueOn
    use(pane.switch)
    calendars.run

    assert_equal [Step::NSControlStateValueOff, false], [pane.switch.state, pane.why_not.hidden?]
    assert_includes pane.why_not.string_value.to_s, "Privacy & Security"
  end

  # An office whose bakery is open for whoever follows a link to an order.
  def office_that_follows(ask: ->(*) { 1 })
    staff = Bakery::RemindStaff.new(nil)
    @office.status_item.remove
    history = Bakery::UndoHistory.new
    @office = MacOS::Office.new(Bakery::House.new(records, history:, reminders: staff, presenters: Bakery::Presenters::Mac.new), history, MacOS::Forgetful.new, ask:)
    @office.set_up
    staff.about(records)
    @office.show
  end

  def test_the_link_in_a_pickup_s_event_shows_its_order
    office_that_follows
    link = Step::NSURL.url_with_string(Bakery::MacOS.links.kept("sample-3", "one", "1a"))
    @office.application(APP, open_ur_ls: [link, Step::NSURL.url_with_string("https://example.com/")])

    assert_equal "sample-3", desk.selected
  end

  def test_a_link_to_an_order_that_is_not_here_says_so_and_changes_nothing
    said = []
    office_that_follows(ask: ->(title, text, *) { (said << [title, text]) && 0 })
    before = [desk.selected, records.changes.to_a.size]
    @office.follow([Step::NSURL.url_with_string(Bakery::MacOS.links.added("unheard-of"))])
    # It is said in a turn of the app after this one.
    Watch.await { turn && said.any? }

    assert_equal [["That Order Isn’t Here", "It isn’t in the bakery that is open."]], said
    assert_equal before, [desk.selected, records.changes.to_a.size]
  end

  # An office with a search that stands in, and in it an order that somebody entered.
  def office_that_is_searched(ask: ->(*) { 1 })
    @index = FakeIndex.new
    @search = Bakery::KeepSearch.new(@index, FakeRecord.new, Bakery::Presenters::ElsewherePresenter.new)
    draft = OrderParts.draft(records, history: FakeHistory.new)
    draft.change_customer(name: "Ansel Birch")
    @entered = draft.write_down
    @search.about(records, domain: "own", domains: ["own"])
    @index.run
    @office.status_item.remove
    history = Bakery::UndoHistory.new
    @office = MacOS::Office.new(Bakery::House.new(records, history:, search: @search, presenters: Bakery::Presenters::Mac.new), history, MacOS::Forgetful.new, ask:)
    @office.set_up
    @office.show
  end

  def chosen_in_the_search(identifier)
    activity = Step::NSUserActivity.alloc.init_with_activity_type(Step::CSSearchableItemActionType)
    activity.user_info = { Step::CSSearchableItemActivityIdentifier => identifier }
    @office.application(APP, continue_user_activity: activity)
  end

  def test_a_result_of_the_search_shows_what_it_is_of
    office_that_is_searched
    before = records.changes.to_a.size

    assert chosen_in_the_search("own/order/#{@entered}")
    assert_equal @entered, desk.selected
    chosen_in_the_search("own/customer/#{OnRecord.order(records, @entered).customer.id}")

    assert_equal "Ansel Birch", main.room("Customers").table.chosen.name
    @office.show_result("idea", records.showpieces.all.first.id)

    assert_equal records.showpieces.all.first.id, main.room("Showpieces").idea.id
    assert_equal before, records.changes.to_a.size
  end

  def test_a_result_that_is_not_in_the_open_bakery_says_so
    said = []
    office_that_is_searched(ask: ->(title, _text, *) { (said << title) && 0 })
    chosen_in_the_search("elsewhere/order/#{@entered}")
    # It is said in a turn of the app after this one.
    Watch.await { turn && said.any? }

    assert_equal ["That Isn’t Here"], said
    refute @office.application(APP, continue_user_activity: Step::NSUserActivity.alloc.init_with_activity_type("com.example.other"))
  end

  def test_a_search_that_goes_on_in_the_app_looks_among_all_orders
    office_that_is_searched
    activity = Step::NSUserActivity.alloc.init_with_activity_type(Step::CSQueryContinuationActionType)
    activity.user_info = { Step::CSSearchQueryString => "Ansel" }
    @office.application(APP, continue_user_activity: activity)

    assert_equal [@entered], desk.found.lines.map(&:id)
  end

  def test_the_settings_turn_the_search_off_on_this_mac
    office_that_is_searched
    switch = search_switch(@office.settings)

    assert_equal [Step::NSControlStateValueOn, true], [switch.state, switch.enabled?]
    switch.state = Step::NSControlStateValueOff
    use(switch)
    @index.run

    assert_equal [false, true], [Looking.at(desk.house.search).on, @index.items.empty?]
  end

  def search_switch(settings) = all(settings.tabs.child_view_controllers.object_at_index(2).view, Step::NSSwitch).find { |one| one.accessibility_label.to_s == "Show in Search" }

  def test_a_program_from_a_clone_says_beside_the_switch_that_nothing_is_found
    settings = @office.settings
    switch = search_switch(settings)

    assert_equal [Step::NSControlStateValueOff, false], [switch.state, switch.enabled?]
    assert(all(settings.tabs.child_view_controllers.object_at_index(2).view, Step::NSTextField).any? { |field| field.string_value.to_s == Looking.at(desk.house.search).why_not && !field.hidden? })
    refute Bakery::MacOS.search.possible?
  end

  def test_a_cake_is_drawn_for_the_search_as_a_picture
    png = MacOS::SearchPicture.png(Bakery::Presenters::LooksPresenter.new.look(Bakery::Telling.look(records.showpieces.all.first.cake)))

    assert_equal "\x89PNG".b, png.bytes.read_bytes(4)
  end

  def test_an_order_of_the_sample_says_why_it_stays_out_of_calendars
    window = open(11)
    item = item("Order", "addToCalendar:")

    refute window.validate_menu_item(item)
    assert_equal "Sample orders stay in the app.", item.tool_tip.to_s
  end

  def test_the_menu_of_a_thing_has_only_what_applies
    APP.front = main.window
    desk.select("sample-1")
    @office.advance("sample-1")
    menu = orders.table.menu
    menu.delegate.menu_needs_update(menu)

    assert_equal ["Open", "Mark as Not Paid", "Order One Like This", "Add to Showpieces…", "Cancel Order"], menu.item_array.to_a.reject { |item| item.hidden? || item.separator_item? }.map(&:title)
  end

  def test_there_is_room_for_a_few_rules
    main.find_by_rules(nil)
    main.window.layout_if_needed

    assert_equal 100, orders.rule_bar.view.frame.size.height
  end

  def test_no_key_is_for_two_commands
    keys = commands.reject { |item| item.key.empty? }.uniq.map { |item| [item.key, item.holding.sort] }

    assert_equal keys.uniq, keys
  end

  def test_the_oven_shows_what_bakes_and_its_timer_how_long
    choose("Kitchen", "putNextCakeIn:")
    @clock.pass(20)
    desk.work.look_at_the_clock
    oven = room("Oven")

    assert_equal 1, oven.baking.number_of_rows
    bar = oven.baking.view_at_column(3, row: 0, make_if_necessary: true)

    assert_in_delta 20.0 / 69, bar.double_value
    assert find(@office.timer_panel.panel.content_view, Step::NSTextField) { |label| label.string_value == "49 min left, Tobias Marsh" }
  end

  # The spinner is movement that the office adds. The setting is the Mac's, so this stands in for both of its
  # answers where the office asks for it, and tells the office of a change as macOS does.
  def test_with_reduce_motion_the_oven_s_timer_has_no_spinner
    asked = MacOS::Build.method(:motion?)
    MacOS::Build.define_singleton_method(:motion?) { true }
    choose("Kitchen", "putNextCakeIn:")
    content = @office.timer_panel.panel.content_view
    spinner = find(content, Step::NSProgressIndicator)
    changed = -> { Step::NSWorkspace.shared_workspace.notification_center.post_notification_name(Step::NSWorkspaceAccessibilityDisplayOptionsDidChangeNotification, object: nil) }

    refute spinner.hidden?
    MacOS::Build.define_singleton_method(:motion?) { false }
    changed.call

    assert spinner.hidden?
    assert find(content, Step::NSTextField) { |label| label.string_value.end_with?("min left, Tobias Marsh") }
  ensure
    MacOS::Build.define_singleton_method(:motion?, asked) if asked
    changed&.call
  end

  # Types into a field, whose block hears it.
  def type(field, text)
    field.string_value = text
    field.text_did_change(Step::NSNotification.notification_with_name("typed", object: Step::NSTextView.new))
  end

  # The pantry, with a shelf selected.
  def shelf(name)
    room("Pantry").tap { |pantry| pantry.table.choose(records.shelves.pantry[name].id) }
  end

  # What a table shows of the selected thing in a column.
  def cell(table, column) = table.view_at_column(table.column_with_identifier(column), row: table.selected_row, make_if_necessary: true)

  # A screen full of cells takes AppKit longer to make than an act may.
  def test_a_list_has_the_cells_again_that_it_had_before_a_search_found_nothing
    main.go_to("All Orders")
    table = room("Orders").table
    cells = -> { (0...table.number_of_rows).map { |row| table.view_at_column(0, row:, make_if_necessary: true).to_ptr.address } }
    before = cells.call
    main.look_for("no such order")
    turn
    main.end_search(nil)
    turn
    after = cells.call

    assert_empty after - before
    # A row for each.
    assert_equal table.number_of_rows, after.uniq.size
  end

  def test_a_delivery_goes_onto_a_shelf_as_the_note_has_it
    pantry = shelf("Lemons")

    assert_operator cell(pantry.table, "level").double_value, :<, 0.25
    pantry.put_away_delivery(nil)
    fields = pantry.sheet.fields
    type(fields.last, "lots")

    refute find(pantry.sheet.sheet.window.content_view, Step::NSButton) { |button| button.title == "Put on Shelf" }.enabled?
    type(fields.last, "2")
    type(fields.first, "2")

    assert find(pantry.sheet.sheet.window.content_view, Step::NSTextField) { |label| label.string_value == "On the shelf: 15 now, 41 after this" }
    pantry.sheet.sheet.finish(nil)

    assert_equal ["Lemons", "41"], [pantry.table.chosen.name, cell(pantry.table, "shelf").text_field.string_value]
    undo

    assert_equal 15, records.shelves.pantry.on_shelf("Lemons")
  end

  def test_an_ingredient_is_added_with_what_it_comes_in
    pantry = room("Pantry")
    pantry.new_ingredient(nil)
    sheet = pantry.sheet
    type(sheet.name, "Pistachios")
    type(sheet.unit, "lb")
    type(sheet.packages.first.one, "bag")

    refute find(sheet.sheet.window.content_view, Step::NSButton) { |button| button.title == "Add to Pantry" }.enabled?
    type(sheet.packages.first.holds, "2.5")
    sheet.harmless.perform_click(nil)
    sheet.sheet.finish(nil)

    assert_empty records.shelves.pantry["Pistachios"].contains

    assert_equal ["2.5 lb", "2 bags"], records.shelves.pantry["Pistachios"].then { |one| [Bakery::Words.amount(one.packages.first.holds, one.unit), one.packages.first.count(2)] }
    pantry.table.choose(records.shelves.pantry["Pistachios"].id)
    pantry.edit_ingredient(nil)

    assert_equal %w[bag bags], pantry.sheet.packages.first.then { |row| [row.one.text, row.several.text] }
    refute pantry.validate_user_interface_item(item("Kitchen", "dropIngredient:")).then { shelf("Flour").validate_user_interface_item(item("Kitchen", "dropIngredient:")) }
  end

  # What asks an owner about the bakery that a Keeper has.
  def safekeeping_of(keeper, kind = MacOS::Safekeeping, ask: ->(*) { 0 }, **)
    kind.new(Bakery::Opening.new(Bakery::OpenBakery.new(keeper, sample: Bakery::Sample.method(:visit), **), reachable: true, presenters: Bakery::Presenters::Mac.new), ask:)
  end

  # Whoever chooses an empty folder as the copy.
  class ChoosesACopy < MacOS::Safekeeping
    attr_accessor :copy

    private

    def choose_copy = copy
  end

  # The alert that refuses the copy says it, and the question comes back.
  bug "A copy that is refused while the bakery can't open is followed by a second word that nothing has changed",
      :test_a_refused_copy_says_once_that_nothing_has_changed
  def test_a_refused_copy_says_once_that_nothing_has_changed
    Dir.mktmpdir do |folder|
      path = File.join(folder, "Bakery")
      open_bakery(path, "Look Around")
      File.write(File.join(path, Bakery::Journal::NAME), "?\n", mode: "a")
      keeper = Bakery::Keeper.new(path)
      told = []
      answers = ["Bring Back a Copy…", "OK"]
      safekeeping = safekeeping_of(keeper, ChoosesACopy, ask: ->(_title, text, *buttons) { (told << text) && (buttons.index(answers.shift) || (buttons.size - 1)) })
      safekeeping.copy = File.join(folder, "Empty").tap { |empty| Dir.mkdir(empty) }

      refute safekeeping.open
      assert_equal 3, told.size, told
      assert_equal 1, told.drop(1).join(" ").scan(/nothing has (been )?changed/i).size, told.drop(1).join("\n")
    ensure
      keeper&.close
    end
  end

  # Opens a bakery in a folder, and answers what the app asks by the button's name.
  def open_bakery(folder, *answers)
    asked = []
    keeper = Bakery::Keeper.new(folder)
    safekeeping = safekeeping_of(keeper, ask: ->(title, _text, *buttons) { (asked << title) && buttons.index(answers.shift) })
    [safekeeping.open && keeper.records, asked]
  ensure
    keeper&.close
  end

  def test_the_first_start_asks_how_to_begin_and_the_next_one_goes_on
    Dir.mktmpdir do |folder|
      records, = open_bakery(File.join(folder, "a"), "Look Around")

      assert_equal 11, records.orders.all.size
      assert_equal [[], ["Welcome to Your Bakery"]], open_bakery(File.join(folder, "b"), "Begin Empty").then { |empty, asked| [empty.orders.all, asked] }
      assert_equal [11, []], open_bakery(File.join(folder, "a")).then { |again, asked| [again.orders.all.size, asked] }
    end
  end

  def test_the_first_question_comes_once_the_app_has_started
    Dir.mktmpdir do |folder|
      keeper = Bakery::Keeper.new(File.join(folder, "Bakery"))
      APP.delegate = MacOS::Opening.new(safekeeping_of(keeper, ask: ->(_, _, *buttons) { buttons.index("Look Around") }), MacOS::Forgetful.new)

      refute_path_exists keeper.path
      APP.delegate.application_did_finish_launching(nil)

      assert_equal 11, keeper.records.orders.all.size
      APP.delegate.status_item.remove
    ensure
      keeper&.close
    end
  end

  def test_damage_is_said_and_somebody_can_go_on_without_it
    Dir.mktmpdir do |folder|
      open_bakery(folder, "Begin Empty")
      File.write(File.join(folder, Bakery::Journal::NAME), "?\n", mode: "a")

      assert_nil open_bakery(folder, "Quit").first
      records, asked = open_bakery(folder, "Go On Without")

      assert_equal 5, records.flavors.all.size
      assert_equal ["The bakery can’t open."], asked
    end
  end

  def test_a_file_that_the_app_can_t_make_sense_of_is_said_and_somebody_can_begin_anew
    Dir.mktmpdir do |folder|
      Bakery::Journal.write(File.join(folder, Bakery::Journal::NAME), [Bakery::Change.new(id: "x", at: 1, act: "A", writes: { %w[order o1] => { "here" => Bakery::Write.new(true, []) } })])

      _, printed = capture_io { assert_nil open_bakery(folder, "Quit").first }

      assert_match(/forms\.rb/, printed)
      capture_io { assert_equal ["The bakery can’t open.", "Welcome to Your Bakery"], open_bakery(folder, "Begin Empty", "Begin Empty").last }
    end
  end

  def test_whatever_goes_wrong_as_the_app_opens_is_said
    Dir.mktmpdir do |folder|
      asked = []
      safekeeping = safekeeping_of(Bakery::Keeper.new(folder), ask: ->(title, _, *buttons) { (asked << [title, buttons]) && 0 })
      safekeeping.define_singleton_method(:open) { raise "a fault" }
      opening = MacOS::Opening.new(safekeeping, MacOS::Forgetful.new)
      capture_io { opening.application_did_finish_launching(nil) }

      assert_equal [["The bakery can’t open.", ["Quit"]]], asked
      assert APP.quit?
    end
  end

  # Prints what somebody sees of the app once the main window of a bakery with the sample shows. Its height tells whether it is as somebody
  # left it: on a small screen, no width but the least one fits.
  OPENED = <<~'RUBY'
    place = ENV.fetch("PLACE")
    Bakery::Folder.new(place).then { |folder| Bakery::Sample.visit(folder.records) && folder.close }
    Bakery::MacOS.define_singleton_method(:place) { place }
    # An app of its own would put what it has into the search of this Mac.
    Bakery::MacOS.define_singleton_method(:search) { Bakery::KeepSearch.new }
    app = Step::NSApplication.shared_application
    Step::NSTimer.scheduled_timer_with_time_interval(0.1, repeats: true) do |_|
      window = app.windows.to_a.find { |one| one.visible? && one.title == "Bakery" } or next
      print [Step::NSBundle.main_bundle.bundle_identifier, Step::NSProcessInfo.process_info.process_name, window.subtitle, app.main_menu.item_at_index(0).title, window.frame.size.height.round].join(", ")
      $stdout.flush
      exit!(0)
    end
    Bakery::MacOS.run
  RUBY

  # The one trial has one file of settings, which macOS keeps, empty or not.
  def test_the_bakery_opens_as_an_app_of_its_own_as_somebody_left_it_in_a_clone
    app = OwnApp.new("Check")
    clone = "#{app.identifier}.clone"
    # Not by their files, since macOS goes on with what it read of those before.
    defaults = Step::NSUserDefaults.standard_user_defaults
    defaults.remove_persistent_domain_for_name(app.identifier)
    defaults.set_persistent_domain({ "NSWindow Frame #{app.identifier} office" => "100 100 1200 600 0 0 1728 1086 ", "NSWindow Frame Other" => "1" }, for_name: clone)
    Dir.mktmpdir do |place|
      script = "Bakery::MacOS::Memory.new(Bakery::MacOS.trial, #{clone.dump})\n#{OPENED}"

      said = app.said(script, PLACE: place)

      # macOS can have something to say first.
      assert_equal "#{app.identifier}, Cakery, This Week, Cakery, 600", said.lines.last, said
    end
  ensure
    [app.identifier, clone].each { |name| defaults&.remove_persistent_domain_for_name(name) }
    FileUtils.rm_f([app.settings, app.settings(clone)])
  end

  def test_a_bakery_with_years_of_orders_says_that_it_opens
    said = []
    safekeeping = MacOS::Safekeeping.new(Struct.new(:door).new([nil, nil]))
    safekeeping.define_singleton_method(:meanwhile) { Bakery::ViewModels::Notice.new("Opening Your Bakery", "It has years of orders, so this takes a moment.") }
    safekeeping.define_singleton_method(:open) { said.concat(APP.windows.to_a.select(&:visible?).map { |window| [window.title, window.frame.size.width > 250] }) && nil }
    # As main.rb does.
    GC.disable
    MacOS::Opening.new(safekeeping, MacOS::Forgetful.new).application_did_finish_launching(nil)

    # Nobody has turned the run loop since, so the window that says it turned them on.
    refute GC.enable
    assert_includes said, ["Cakery", true]
    assert APP.quit?
  end

  def test_ruby_collects_garbage_while_the_app_waits_for_icloud
    off = looking = nil
    share = Object.new
    share.define_singleton_method(:look) { nil }
    share.define_singleton_method(:stop_looking) do
      off = GC.enable
      looking.stop
    end
    GC.disable
    looking = MacOS::LookingWindow.new([share, Bakery::ViewModels::Sharing.new.tap { |shown| shown.longest_look = 0 }])
    looking.wait

    assert_equal false, off
  ensure
    GC.enable
  end

  # AppKit may put a view anywhere whose constraints leave that open.
  def test_the_words_of_a_form_have_one_place_without_an_order
    desk.select(nil)
    main.window.layout_if_needed
    words = find(main.form.view, Step::NSTextField) { |label| label.string_value == "No Order Selected" }

    refute words.has_ambiguous_layout?
    assert_operator words.superview.frame.size.height, :<, 60
  end

  def test_an_empty_bakery_says_what_to_do_first
    office = office_of(BakeryParts.empty.tap { |records| BakeryParts.beginning(records).call })
    office.set_up
    main = office.main_window
    main.go_to("This Week")

    assert find(main.room("Orders").view, Step::NSButton) { |button| button.title == "New Order" && !button.hidden_or_has_hidden_ancestor? }
    OrderParts.take(records, history: office.desk.history).call(allergy_free: true)

    refute find(main.room("Orders").view, Step::NSButton) { |button| button.title == "New Order" && !button.hidden_or_has_hidden_ancestor? }
    MacOS::Sidebar::ROOMS.each { |name| main.go_to(name) }

    assert find(main.room("Showpieces").view, Step::NSButton) { |button| button.title == "New Showpiece…" && !button.hidden_or_has_hidden_ancestor? }
    assert_empty records.shelves.pantry.low - records.orders.all.first.cake.takes.keys.map { |id| records.shelves.pantry[id].name }
  ensure
    office.status_item.remove if office
  end

  def test_a_search_leads_to_the_orders_from_any_room
    main.go_to("Pantry")
    main.look_for("no such cake")

    assert_equal ["All Orders", "No Orders Found"], [main.window.subtitle, desk.found.nothing.title]
    main.end_search(nil)

    assert_equal 11, orders.table.number_of_rows
  end

  def test_an_order_that_is_dropped_on_the_oven_s_table_bakes
    baking = room("Oven").baking
    drag = Dragging.of(MacOS::Carrying.pick_up(Looking.at(desk.house.order(OnRecord.order(records, 3).id)).line))

    assert_equal Step::NSDragOperationMove, baking.table_view(baking, validate_drop: drag, proposed_row: 0, proposed_drop_operation: 0)
    baking.table_view(baking, accept_drop: drag, row: 0, drop_operation: 0)

    assert_equal 1, baking.number_of_rows
    assert_equal Step::NSDragOperationNone, baking.table_view(baking, validate_drop: drag, proposed_row: 0, proposed_drop_operation: 0)
  end

  def test_the_orders_of_years_are_in_columns_by_their_dates
    dates = room("By Date")
    dates.columns.load_column_zero
    path = OrderParts.dates(records).path(OnRecord.order(records, 2))
    select = -> { dates.send(:places_of, path).then { |first, *others| dates.columns.selection_index_path = others.reduce(Step::NSIndexPath.index_path_with_index(first)) { |places, at| places.index_path_by_adding_index(at) } } }
    select.call
    dates.choose(nil)

    assert_equal [2, 4], [order.number, dates.columns.selection_index_path.length]
    order.then { |now| edit.change(pickup: now.pickup + (400 * 86_400)) }

    assert_operator dates.columns.selection_index_path.length, :<, 4
  end

  def test_a_flavor_is_completed_as_somebody_types_it
    desk.select("sample-3")
    tokens = find(form("Cake"), Step::NSTokenField)

    assert_equal ["Chocolate"], tokens.delegate.token_field(tokens, completions_for_substring: "ch", index_of_token: 0, index_of_selected_item: nil)
  end

  # Chooses a copy without the panel that asks for one.
  class Chosen < MacOS::Safekeeping
    attr_accessor :copy

    private

    def choose_copy = copy
  end

  def test_a_copy_comes_back_in_the_same_app_and_one_that_is_no_good_changes_nothing
    Dir.mktmpdir do |path|
      answers = [0]
      keeper = Bakery::Keeper.new(File.join(path, "bakery"))
      safekeeping = safekeeping_of(keeper, Chosen, ask: ->(*) { answers.shift })
      office = MacOS::Office.new(safekeeping.open, safekeeping.history, MacOS::Forgetful.new, safekeeping:)
      office.application_did_finish_launching(nil)
      safekeeping.copy = File.join(path, "copy").tap { |copy| keeper.copy_to(copy).then { |work| nil while work.go_on } }
      OrderParts.take(keeper.records, history: office.desk.history).call(allergy_free: true)
      answers.push(1)
      office.bring_back_copy(nil)

      assert_equal [11, 11], [keeper.records.orders.all.size, office.main_window.room("Orders").table.number_of_rows]
      safekeeping.copy = path
      answers.push(1, 0)
      main = office.main_window
      office.bring_back_copy(nil)

      assert_same main, office.main_window
      OrderParts.take(keeper.records, history: office.desk.history).call(allergy_free: true)

      assert_equal 12, keeper.records.orders.all.size
    ensure
      office.status_item.remove if office
      keeper&.close
    end
  end

  # An owner with a bakery in a folder, who types passwords and chooses places without the panels that
  # ask for these.
  class Locking < Chosen
    attr_accessor :chosen_place, :passwords
    attr_reader :notices

    private

    def choose_place = chosen_place

    def new_password(controller, _shown)
      word = passwords.shift or return false
      controller.first(word)
      controller.again(word)
      true
    end

    def old_password(notice)
      (@notices ||= []) << notice.text
      passwords.shift
    end
  end

  def with_an_owner(answers, **)
    Dir.mktmpdir do |path|
      asked = []
      keeper = Bakery::Keeper.new(File.join(path, "bakery"))
      safekeeping = safekeeping_of(keeper, Locking, ask: ->(title, *) { (asked << title) && answers.shift }, **)
      answers.push(0)
      office = MacOS::Office.new(safekeeping.open, safekeeping.history, MacOS::Forgetful.new, safekeeping:)
      office.application_did_finish_launching(nil)
      asked.clear
      yield path, keeper, safekeeping, office, asked
    ensure
      office.status_item.remove if office
      keeper&.close
    end
  end

  # Turns the run loop until the block gives true, for as long as a busy Mac may take.
  def turn_until
    ends = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 120
    turn until yield || Process.clock_gettime(Process::CLOCK_MONOTONIC) > ends
  end

  def test_an_owner_goes_on_while_a_copy_is_locked_and_brings_it_back_with_its_password
    with_an_owner(answers = []) do |path, keeper, safekeeping, office, asked|
      safekeeping.chosen_place = [File.join(path, "Copy.age"), true]
      safekeeping.passwords = %w[tart tarts tart]
      office.make_copy(nil)

      assert_equal ["Locking the Copy", false], [find(safekeeping.copying.window.content_view, Step::NSTextField).string_value, office.validate_menu_item(item("File", "makeCopy:"))]
      OrderParts.take(keeper.records, history: office.desk.history).call(allergy_free: true)
      turn_until { safekeeping.copying.nil? }

      assert_equal [12, [], true], [keeper.records.orders.all.size, asked, File.file?(File.join(path, "Copy.age"))]
      safekeeping.copy = File.join(path, "Copy.age")
      answers.push(1)
      office.bring_back_copy(nil)

      assert_equal ["Enter the password that it was locked with.", "The password is wrong, or the file is damaged."], safekeeping.notices
      assert_equal [11, 11], [keeper.records.orders.all.size, office.main_window.room("Orders").table.number_of_rows]
    end
  end

  # What gets a copy from iCloud in so many turns, or never comes to its end.
  Coming = Struct.new(:turns, :stopped) do
    def go_on = (self.turns -= 1).positive?
    def files = nil
    def stop = self.stopped = true
  end

  def test_a_locked_copy_comes_from_icloud_before_anybody_types_its_password
    coming = [endless = Coming.new(1_000_000), Coming.new(100)]
    with_an_owner(answers = [], fetching: ->(_path) { coming.shift }) do |path, keeper, safekeeping, office, asked|
      safekeeping.chosen_place = [safekeeping.copy = File.join(path, "Copy.age"), true]
      safekeeping.passwords = %w[tart tart]
      office.make_copy(nil)
      turn_until { safekeeping.copying.nil? }
      answers.push(1, 1)
      Step::NSTimer.timer_with_time_interval(0.5, repeats: false) { |_timer| APP.modal_window&.then { |window| find(window.content_view, Step::NSButton).perform_click(nil) } }.then { |timer| Step::NSRunLoop.main_run_loop.add_timer(timer, for_mode: Step::NSRunLoopCommonModes) }
      main = office.main_window
      office.bring_back_copy(nil)

      assert_equal [true, nil, main], [endless.stopped, safekeeping.notices, office.main_window]
      office.bring_back_copy(nil)

      assert_equal [["Enter the password that it was locked with."], ["Bring back “Copy.age”?"] * 2, 11], [safekeeping.notices, asked, keeper.records.orders.all.size]
      refute_same main, office.main_window
    end
  end

  # A copy without a password is there before anybody could read a window, or shows how far it is.
  def test_an_owner_goes_on_while_a_copy_is_made
    with_an_owner([]) do |path, keeper, safekeeping, office, asked|
      safekeeping.chosen_place = [File.join(path, "Copy"), false]
      office.make_copy(nil)

      assert_equal [nil, true, []], [safekeeping.copying, Bakery::Folder.here?(File.join(path, "Copy")), asked]
      years = Struct.new(:done, :more) { def go_on = more }.new(0.25, true)
      keeper.define_singleton_method(:copy_to) { |_path| years }
      office.make_copy(nil)
      window = safekeeping.copying

      assert_equal ["Copying the Bakery", 0.25, false], [find(window.window.content_view, Step::NSTextField).string_value, window.bar.double_value, office.validate_menu_item(item("File", "makeCopy:"))]
      years.more = false
      turn_until { safekeeping.copying.nil? }

      assert_empty asked
    end
  end

  def test_whoever_would_rather_not_type_a_password_changes_nothing
    with_an_owner(answers = []) do |path, keeper, safekeeping, office, asked|
      safekeeping.chosen_place = [File.join(path, "Copy.age"), true]
      safekeeping.passwords = []
      office.make_copy(nil)

      assert_nil safekeeping.copying
      assert_equal ["bakery"], Dir.children(path)
      safekeeping.passwords = ["tart"]
      office.make_copy(nil)
      turn_until { safekeeping.copying.nil? }
      safekeeping.copy = File.join(path, "Copy.age")
      main = office.main_window
      answers.push(1)
      office.bring_back_copy(nil)

      assert_equal ["Bring back “Copy.age”?"], asked
      assert_same main, office.main_window
      assert_equal 11, keeper.records.orders.all.size
    end
  end

  def test_a_copy_that_somebody_stops_and_one_that_the_end_of_the_app_stops_leave_nothing
    with_an_owner(answers = []) do |path, _, safekeeping, office, asked|
      safekeeping.chosen_place = [File.join(path, "Copy.age"), true]
      safekeeping.passwords = %w[tart tart]
      office.make_copy(nil)
      find(safekeeping.copying.window.content_view, Step::NSButton).perform_click(nil)

      assert_nil safekeeping.copying
      office.make_copy(nil)
      answers.push(0, 1)

      assert_equal [Step::NSTerminateCancel, Step::NSTerminateNow], Array.new(2) { office.application_should_terminate(nil) }
      assert_equal [["The copy isn’t ready yet."] * 2, ["bakery"]], [asked, Dir.children(path)]
    end
  end

  # A copy with as much to do as a test says. The window of one that somebody waits for is modal.
  Copying = Struct.new(:turns, :stopped) do
    def shown = @shown ||= Bakery::ViewModels::Copy.new.tap { |copy| copy.title = "Bringing Back the Copy" }
    def begin = go_on
    def stop = self.stopped = true

    def go_on
      self.turns -= 1
      look
    end

    def look
      shown.more = turns.positive?
      shown.done = 1.0 / (turns + 1)
      shown.words = "so far"
    end
  end

  def test_the_window_of_a_copy_ends_the_wait_at_the_end_and_when_somebody_stops
    copy = Copying.new(5)

    assert MacOS::CopyWindow.new([copy, copy.shown]).wait
    endless = Copying.new(100_000)
    window = MacOS::CopyWindow.new([endless, endless.shown])
    Step::NSTimer.timer_with_time_interval(0.1, repeats: false) { |_timer| window.stop(nil) }.then { |timer| Step::NSRunLoop.main_run_loop.add_timer(timer, for_mode: Step::NSRunLoopCommonModes) }

    refute window.wait
    assert_equal [nil, true, false, false], [copy.stopped, endless.stopped, window.window.visible?, window.under_way?]
  end

  # An invitation that somebody opened as the app starts ends whatever window waits.
  def test_a_copy_is_given_up_on_when_something_else_ends_the_wait_for_it
    endless = Copying.new(100_000)
    window = MacOS::CopyWindow.new([endless, endless.shown])
    Step::NSTimer.timer_with_time_interval(0.1, repeats: false) { |_timer| APP.abort_modal }.then { |timer| Step::NSRunLoop.main_run_loop.add_timer(timer, for_mode: Step::NSRunLoopCommonModes) }

    refute window.wait
    assert_equal [true, false, false], [endless.stopped, window.window.visible?, window.under_way?]
  end

  def test_a_new_password_is_judged_as_somebody_types_it_and_stays_in_no_field
    controller, form = Bakery::Opening.new(Bakery::OpenBakery.new(Struct.new(:records).new(records), sample: nil), presenters: Bakery::Presenters::Mac.new).new_password
    question = MacOS::PasswordQuestion.new(form.question, { "Password" => Step::NSTextContentTypeNewPassword, "The same again" => Step::NSTextContentTypeNewPassword }, "Lock") do |first, again|
      controller.first(first)
      controller.again(again)
      controller.look
      [form.complete, form.why_not || form.warning]
    end
    fields = question.alert.accessory_view.subviews.to_a.grep(Step::NSSecureTextField)
    said = [["tart", ""], ["tart", "tort"], ["tart", "tart"], ["violin gravel osprey teapot"] * 2].map do |words|
      fields.zip(words) { |field, word| field.string_value = word }
      question.control_text_did_change(nil)
      [question.alert.buttons.first_object.enabled?, question.note.string_value[/easy|same/]]
    end

    assert_equal [[false, "easy"], [false, "same"], [true, "easy"], [true, nil]], said
    assert_equal ["Password", "The same again"], fields.map(&:accessibility_label)
    assert_equal [Step::NSTextContentTypeNewPassword], fields.map(&:content_type).uniq
    question.alert.define_singleton_method(:run_modal) { Step::NSAlertFirstButtonReturn }

    assert_equal ["violin gravel osprey teapot"] * 2, question.ask
    assert_equal ["", ""], fields.map(&:string_value)
  end

  # What locks a copy takes a gem more than what opens one.
  def test_somebody_can_choose_a_locked_copy_wherever_the_app_can_open_one
    panels = [true, false].map do |opens|
      shown = Bakery::ViewModels::Opening.new.tap { |one| one.opens_locked = opens }
      door = [Object.new.tap { |one| one.define_singleton_method(:look) { nil } }, shown]
      MacOS::Safekeeping.new(Struct.new(:door).new(door)).send(:panel_for_copies).then { |panel| [panel.can_choose_files?, panel.message[/file/], panel.can_choose_directories?] }
    end

    assert_equal [[true, "file", true], [false, nil, true]], panels
  end

  def test_the_panel_for_a_copy_says_what_each_kind_is_and_keeps_the_name
    panel = Step::NSSavePanel.save_panel
    choice = MacOS::LockChoice.new(panel, "Bakery 2027-03-01", "Bakery 2027-03-01.age")
    before = [choice.locked?, panel.message]
    panel.name_field_string_value = "March"
    choice.box.perform_click(nil)

    assert_equal [false, "The copy is a folder with every order, customer, and photo."], before
    assert_equal [true, "March.age", "The copy is one file, which nobody can read without the password."], [choice.locked?, panel.name_field_string_value, panel.message]
    choice.box.perform_click(nil)

    assert_equal "March", panel.name_field_string_value
  end

  # Each had all of the bakery's orders with it.
  def test_the_windows_of_a_bakery_go_once_a_copy_took_its_place
    Dir.mktmpdir do |path|
      answers = [0]
      keeper = Bakery::Keeper.new(File.join(path, "bakery"))
      safekeeping = safekeeping_of(keeper, Chosen, ask: ->(*) { answers.shift })
      office = MacOS::Office.new(safekeeping.open, safekeeping.history, MacOS::Forgetful.new, safekeeping:)
      office.application_did_finish_launching(nil)
      safekeeping.copy = File.join(path, "copy").tap { |copy| keeper.copy_to(copy).then { |work| nil while work.go_on } }
      left = elsewhere { opened_in(office) }
      answers.push(1)
      elsewhere { office.bring_back_copy(nil) }
      20.times { turn && GC.start }

      assert_empty(left.select { |_name, one| one.weakref_alive? }.map(&:first))
    ensure
      office.status_item.remove if office
      keeper&.close
    end
  end

  # Opens what somebody can have open, and gives the name of each class with a weak reference.
  def opened_in(office)
    MacOS::Sidebar::ROOMS.each { |name| office.main_window.go_to(name) }
    office.open_window("sample-3")
    office.order_windows.first.form.show_page("Payment")
    office.show_settings(nil)
    office.show_timer(nil)
    office.takers_of("lemons").keep
    [["Desk", WeakRef.new(office.desk)], *[office.main_window, *office.order_windows, office.settings, office.timer_panel, office.status_item, *office.takers].map { |one| [one.class.name, Step::WeakRef.new(one)] }]
  end

  # Runs the block in a fiber, whose stack goes with it, so that nothing left there keeps a window.
  def elsewhere(&) = Fiber.new(&).resume
  def turn = elsewhere { Step.cf_run_loop_run_in_mode(Step::KCFRunLoopDefaultMode, 0.05, false) }

  def test_the_settings_show_where_the_bakery_is_kept
    settings = MacOS::Settings.new(desk, @office.status_item, "/Users/Shared")

    assert_equal "/Users/Shared", find(settings.tabs.child_view_controllers.object_at_index(2).view, Step::NSPathControl).url.path
  end

  def test_about_cakery_leads_to_the_privacy_policy
    privacy = Looking.at(desk.house.settings).privacy
    credits = @office.credits

    assert_includes credits.string.to_s, privacy.text
    link = credits.attributes_at_index(credits.string.to_s.index(privacy.title), effective_range: nil)[Step::NSLinkAttributeName]

    assert_equal privacy.address, link.absolute_string.to_s
  end

  def test_the_sample_goes_from_the_menu
    choose("Cakery", "deleteSample:", @office)

    assert_empty records.orders.all
    refute @office.validate_menu_item(item("Cakery", "deleteSample:"))
  end

  def test_an_order_takes_a_photo
    desk.select("sample-3")
    Dir.mktmpdir do |folder|
      path = File.join(folder, "cake.png")
      picture = Step::NSBitmapImageRep.alloc.init_with_data(MacOS::Icon.image.tiff_representation)
      picture.representation_using_type(Step::NSBitmapImageFileTypePNG, properties: {}).write_to_file(path, atomically: true)
      main.form.fields(:customer).photo.take(path)
      Watch.await { turn && !FilledIn.new(desk.filling).part(:photo).coming }
    end

    assert_instance_of Step::NSImage, find(form("Customer"), MacOS::PhotoWell).image
  end

  # What brings a photo that is still in iCloud, which arrives when the test says so.
  class FromFar
    attr_reader :progress, :stops

    def initialize
      @progress = Step::NSProgress.discrete_progress_with_total_unit_count(10)
      @stops = 0
    end

    def bring(&arrived) = @arrived = arrived
    def arrive(bytes, trouble = nil) = @arrived.call(bytes, trouble)
    def stop = @stops += 1
  end

  def customer_tab(form = main.form) = form("Customer", form)
  def said(view) = all(view, Step::NSTextField).reject(&:hidden_or_has_hidden_ancestor?).map(&:string_value).map(&:to_s)
  def stop_button(view) = find(view, Step::NSButton) { |button| button.title.to_s == "Stop" }

  def test_a_photo_on_its_way_shows_how_far_it_is_and_can_be_stopped
    desk.select("sample-3")
    view = customer_tab

    assert_predicate stop_button(view), :hidden_or_has_hidden_ancestor?
    chosen = FromFar.new
    desk.filling.first.bring_photo(chosen)

    assert_includes said(view), "Getting the photo…"
    assert_equal chosen.progress, find(view, Step::NSProgressIndicator).observed_progress
    use(stop_button(view))

    assert_equal 1, chosen.stops
    assert_predicate stop_button(view), :hidden_or_has_hidden_ancestor?
  end

  def test_a_photo_goes_to_the_order_that_it_was_chosen_for
    desk.select("sample-3")
    view = customer_tab
    chosen = FromFar.new
    main.form.fields(:customer).photo.then { desk.filling.first.bring_photo(chosen) }
    desk.select("sample-8")

    assert_predicate stop_button(view), :hidden_or_has_hidden_ancestor?
    chosen.arrive(MacOS::Icon.image.tiff_representation.then { |data| data.bytes.read_bytes(data.length) })

    assert_equal [nil, true], [OnRecord.order(records, "sample-8").photo, !OnRecord.order(records, "sample-3").photo.nil?]
  end

  def test_a_photo_that_does_not_come_says_so_beside_the_one_that_stays
    desk.select("sample-3")
    view = customer_tab
    chosen = FromFar.new
    desk.filling.first.bring_photo(chosen)
    chosen.arrive(nil, :not_a_picture)

    assert_includes said(view), "The photo couldn’t be added. It isn’t a picture that the bakery can read."
  end

  def test_nobody_takes_an_order_while_its_photo_is_on_its_way
    window = new_order
    filled(window).name = "Ansel Birch"
    chosen = FromFar.new
    filled(window).bring_photo(chosen)
    take = find(window.window.content_view, Step::NSButton) { |button| button.title.to_s == "Take Order" }

    assert_equal [false, false], [take.enabled?, window.validate_menu_item(item("Order", "advanceOrder:"))]
    assert_includes said(window.window.content_view), "Waiting for the photo"
    window.advance_order(nil)

    assert_equal 11, records.orders.all.size
    window.window.close

    assert_equal 1, chosen.stops
  end

  # The system's picker would show the photos of whoever is at the Mac, so another view controller
  # stands in for it.
  def test_the_picker_of_the_library_is_a_sheet_with_room_for_photos
    require_relative "../lib/screens/apple/photo_library"
    stand_in = Step::NSViewController.new.tap { |one| one.view = Step::NSView.alloc.init_with_frame(Step::CGRect[0, 0, 10, 10]) }
    chosen = nil
    system_s = Bakery::PhotoLibrary.method(:picker)
    Bakery::PhotoLibrary.define_singleton_method(:picker) { |&block| (chosen = block) && stand_in }
    desk.select("sample-3")
    customer_tab
    main.form.fields(:customer).photo.choose_from_library(nil)
    sheet = main.window.attached_sheet

    assert_operator sheet.frame.size.width, :>=, 760
    assert_operator sheet.frame.size.height, :>=, 520
    far = FromFar.new
    chosen.call(stand_in, far)
    turn

    assert_equal [true, far], [main.window.attached_sheet.nil?, FilledIn.new(desk.filling).part(:photo).coming]
  ensure
    Bakery::PhotoLibrary.define_singleton_method(:picker, system_s) if system_s
  end

  # A button for the contacts, which an app that is packaged has, with what was asked and what
  # to answer, by the place of a choice.
  def contacts(answers = [], asked = [])
    MacOS::ContactFields.new(desk, ask: lambda do |title, _text, *choices|
      asked << [title, choices]
      answers.shift
    end)
  end

  # A contact that the test makes, as the popover gives one. It asks for nobody's.
  def chosen(given, *numbers)
    require_relative "../lib/screens/apple/contact_card"
    Step::CNMutableContact.new.tap do |contact|
      contact.given_name = given
      contact.phone_numbers = numbers.map { |number| Step::CNLabeledValue.labeled_value_with_label(Step::CNLabelHome, value: Step::CNPhoneNumber.phone_number_with_string_value(number)) }
    end
  end

  def pick(fields, contact)
    fields.instance_variable_set(:@contact, desk.filling.last.fetch(:contact))
    fields.contact_picker(nil, did_select_contact: contact)
    # The questions come in a turn of the app after this one.
    Watch.await { turn && yield }
  end

  def test_the_app_that_runs_from_a_clone_offers_no_contacts
    refute_predicate MacOS, :contacts_explained?
    desk.select("sample-3")

    assert_nil find(customer_tab, Step::NSButton) { |button| button.accessibility_label.to_s == "Choose from Contacts" }
  end

  def test_somebody_of_the_contacts_goes_into_the_order_once_somebody_has_answered
    desk.select("sample-3")
    asked = []
    pick(contacts([1, 0], asked), chosen("Ansel", "555-0199", "555-0177")) { order.customer.name == "Ansel" }

    assert_equal ["Which number of Ansel?", ["home: 555-0199", "home: 555-0177", "Cancel"]], asked.first
    assert_equal ["Ansel", "555-0177"], [order.customer.name, order.customer.phone]
  end

  def test_whoever_cancels_a_question_leaves_the_order_as_it_was
    desk.select("sample-3")
    before = order.customer
    asked = []
    pick(contacts([1], asked), chosen("Ansel", "555-0199")) { !asked.empty? }

    assert_equal [["Replace what is there?", %w[Replace Keep Cancel]], before], [asked.first, order.customer]
  end

  def test_the_button_for_contacts_is_off_for_whoever_may_only_look
    desk.select("sample-3")
    fields = contacts
    fields.show(desk.form)

    assert_predicate fields.view, :enabled?
    may_change(false)
    fields.show(desk.form)

    refute_predicate fields.view, :enabled?
  end

  def test_whoever_may_only_look_can_not_choose_a_photo
    desk.select("sample-3")
    view = customer_tab
    choose = find(view, Step::NSPopUpButton) { |button| button.accessibility_label.to_s == "Choose a Photo" }

    assert_equal [true, ["Choose", "Photos…", "File…"]], [choose.enabled?, choose.item_titles.to_a.map(&:to_s)]
    may_change(false)

    refute_predicate choose, :enabled?
  end

  # AppKit has a view draw before it has a size, as a page that comes in.
  def test_a_cake_with_no_room_draws_nothing
    portrait = MacOS::CakePortrait.new
    portrait.cake = Looking.at(desk.house.showpieces).cakes.first.look

    assert_nil portrait.draw_rect(portrait.bounds)
  end

  def test_the_showpieces_one_by_one
    showpieces = room("Showpieces")
    showpieces.show_one(7)
    showpieces.one.forward(nil)

    assert_equal ["Bon Voyage", showpieces.ideas.first], [showpieces.idea.name, showpieces.idea]
    assert says?(showpieces.card, "Bon Voyage")
    main.window.first_responder.key_down(key("\uF702"))

    assert_equal "Sweet Sixteen", showpieces.idea.name
    main.window.first_responder.key_down(key("\uF703"))
    showpieces.order_this_cake(nil)
    main.window.first_responder.key_down(key("\e"))

    assert_equal showpieces.collection, main.window.first_responder
    assert_equal 2, filled(@office.new_orders.last).tiers
  end

  def test_the_first_showpiece_is_as_large_as_the_others
    showpieces = room("Showpieces")
    main.window.layout_if_needed
    sizes = [0, 1].map do |place|
      showpieces.show_one(place)
      main.window.layout_if_needed
      find(showpieces.one.view, MacOS::CakePortrait) { |portrait| portrait.cake == showpieces.ideas[place].look }.frame.size
    end

    assert_operator sizes.first.width, :>, 300
    assert_equal(*sizes)
  end

  def test_whoever_goes_back_from_a_large_showpiece_finds_that_one_selected
    showpieces = room("Showpieces")
    showpieces.show_one(4)
    showpieces.one.forward(nil)
    showpieces.show_all_cakes(nil)

    assert_equal "Midnight Snack", showpieces.idea.name
    assert says?(showpieces.card, "Midnight Snack")
  end

  def key(characters)
    Step::NSEvent.key_event_with_type(Step::NSEventTypeKeyDown, location: Step::CGPoint[0, 0], modifier_flags: 0, timestamp: 0, window_number: main.window.window_number, context: nil, characters:, characters_ignoring_modifiers: characters, is_a_repeat: false,
                                                                key_code: 0)
  end

  # Whether a text is somewhere in what a controller shows.
  def says?(controller, text) = all(controller.view, Step::NSTextField).any? { |label| label.string_value.include?(text) }

  def test_the_showpieces_are_the_bakery_s_to_change
    showpieces = room("Showpieces")
    showpieces.new_showpiece(nil)
    type(showpieces.sheet.name, "Harvest Moon")
    find(showpieces.sheet.fields.view, Step::NSStepper).then { |tiers| (tiers.integer_value = 4) && use(tiers) }
    showpieces.sheet.sheet.finish(nil)

    assert_equal ["Harvest Moon", 4, 9], [showpieces.idea.name, showpieces.idea.look.tiers, showpieces.collection.number_of_items_in_section(0)]
    showpieces.drop_showpiece(nil)

    assert_equal 8, showpieces.ideas.size
    assert says?(showpieces.card, "No Showpiece Selected")
    main.go_to("This Week")
    desk.select("sample-2")
    choose("Order", "addToShowpieces:")

    assert_equal ["Showpieces", "", ""], [main.window.subtitle, showpieces.sheet.name.text, showpieces.sheet.form.message]
  end

  def test_beside_a_list_is_what_is_selected_in_it
    desk.select("sample-3")
    pantry = shelf("Flour")

    assert_equal [pantry.card, nil], [main.inspector.shown, desk.selected]
    assert says?(pantry.card, "bags of 50 lb")
    main.window.layout_if_needed

    assert_operator main.inspector.view.frame.size.width, :<, 345, "the lists need the room"
    refute main.validate_menu_item(item("Order", "togglePaid:"))
    pantry.table.deselect_all(nil)

    assert says?(pantry.card, "No Shelf Selected")
    main.go_to("This Week")

    assert_equal 3, order.number
    main.go_to("Canceled")

    assert_nil desk.selected
    assert says?(main.form, "No Order Selected")
    assert find(main.form.view, Step::NSDatePicker).hidden_or_has_hidden_ancestor?
  end

  def test_an_order_stays_beside_the_list_that_a_change_took_it_from
    main.go_to("Today")
    desk.select("sample-3")
    edit.change(pickup: order.pickup + (3 * 86_400))

    assert_equal [3, -1], [order.number, orders.table.selected_row]
    main.go_to("Unpaid")

    assert_equal 3, order.number
  end

  # A control of the settings, by what VoiceOver says of it.
  def setting(pane, says) = all(@office.settings.tabs.child_view_controllers.object_at_index(pane).view, Step::NSControl).find { |control| control.accessibility_label == says }

  # An office on a Mac whose notifications `system` shows.
  def office_that_reminds(system)
    history = Bakery::UndoHistory.new
    @records = Bakery::Sample.records(clock: @clock)
    @records.write("New Order", { %w[order sample-3] => { "sample" => nil } })
    staff = Bakery::RemindStaff.new(system, Bakery::Presenters::ElsewherePresenter.new).tap { |one| one.about(@records) }
    @office = MacOS::Office.new(Bakery::House.new(@records, history:, reminders: staff, presenters: Bakery::Presenters::Mac.new), history, MacOS::Forgetful.new)
    @office.set_up
  end

  def switched_on?(switch) = switch.state == Step::NSControlStateValueOn

  def test_somebody_chooses_what_to_hear_of
    system = FakeNotifications.new(@clock)
    office_that_reminds(system)
    pane = @office.settings.reminders

    assert_equal [false, false, false, 0], [switched_on?(pane.cakes), switched_on?(pane.pickups), pane.ahead.enabled?, system.asked]
    [pane.cakes, pane.pickups].each { |switch| switch.perform_click(nil) }
    pane.ahead.text = "1 1/2"
    use(pane.ahead)

    assert_equal [true, true, true, 1, 90], [switched_on?(pane.cakes), switched_on?(pane.pickups), pane.ahead.enabled?, system.asked, system.wishes["ahead"]]
    pane.cakes.perform_click(nil)

    refute system.wishes["cakes"]
  end

  def test_whoever_refuses_notifications_reads_where_to_allow_them
    system = FakeNotifications.new(@clock).tap { |one| one.says = :refused }
    office_that_reminds(system)
    pane = @office.settings.reminders
    note = all(pane.view, Step::NSTextField).find { |text| text.string_value.include?("are off in the settings") }

    assert_nil note
    pane.cakes.perform_click(nil)
    note = all(pane.view, Step::NSTextField).find { |text| text.string_value.include?("are off in the settings") }

    assert_equal [false, false], [switched_on?(pane.cakes), note.hidden?]
    system.standing = :allowed
    @office.application_did_become_active(nil)

    assert_equal [true, true], [switched_on?(pane.cakes), note.hidden?]
  end

  def test_a_program_that_is_no_app_says_why_there_is_nothing_to_choose
    pane = @office.settings.reminders

    assert_equal [false, false], [pane.cakes.enabled?, pane.pickups.enabled?]
    assert(all(pane.view, Step::NSTextField).any? { |text| text.string_value.to_s == Looking.at(desk.house.reminders).why_not && !text.hidden? })
  end

  def test_choosing_a_notification_shows_its_order
    system = FakeNotifications.new(@clock, standing: :allowed, wishes: { "cakes" => true })
    office_that_reminds(system)
    edit("sample-3").advance
    main.go_to("Pantry")
    @office.show
    system.answer(system.waiting.first, :open)

    assert_equal ["sample-3", true], [desk.selected, main.window.visible?]
    main.window.close
  end

  # A cake that got done while somebody is at work in the office.
  def done_while_at_work
    system = FakeNotifications.new(@clock, standing: :allowed, wishes: { "cakes" => true })
    office_that_reminds(system)
    @office.show
    edit("sample-3").advance
    @clock.pass(500)
    system.tell_the_app
    @office.due_panel
  end

  def test_whoever_is_at_work_is_told_without_losing_the_keyboard
    keyboard = nil
    @office.main_window.window.close
    panel = done_while_at_work
    keyboard = main.window.first_responder
    texts = -> { all(panel.panel.content_view, Step::NSTextField).map(&:string_value) }

    assert_equal [true, false], [panel.panel.visible?, panel.panel.key_window?]
    assert_equal "A Cake Is Done", texts.call.first
    assert_equal keyboard, main.window.first_responder
    find(panel.panel.content_view, Step::NSButton) { |button| button.title == "Bake 5 More Minutes" }.perform_click(nil)

    refute_predicate panel.panel, :visible?
    assert_equal 5, Looking.at(desk.house.baking).next_out.left.to_i
  ensure
    main.window.close
  end

  def test_what_somebody_put_away_is_in_the_menu_of_its_order
    panel = done_while_at_work
    find(panel.panel.content_view, Step::NSButton) { |button| button.title == "Show Order" }.perform_click(nil)

    assert_equal ["sample-3", false], [desk.selected, panel.panel.visible?]
    choose("Order", "takeCakeOut:")

    refute main.validate_menu_item(item("Order", "takeCakeOut:"))
    refute main.validate_menu_item(item("Order", "bakeFiveMore:"))
  ensure
    main.window.close
  end

  def test_the_settings_change_how_the_bakery_works
    { [0, "Name"] => "Crumb & Co.", [0, "Time in a day for, tiers"] => "20", [0, "The oven holds, cakes"] => "4", [0, "Begin to bake, hours before the pickup"] => "18", [1, "First tier"] => "65.50" }.each do |place, text|
      setting(*place).then { |field| (field.string_value = text) && use(field) }
    end

    assert_equal ["Crumb & Co.", 20, 4, 65_50, 18], records.then { |records| [records.settings.name, records.settings.working_day.tiers, OnRecord.oven(records).room, records.settings.prices.first_tier, records.settings.working_day.hours["Bake"]] }
    setting(0, "Time in a day for, tiers").then { |field| (field.string_value = "500") && use(field) }

    assert_equal "99", setting(0, "Time in a day for, tiers").string_value
    @office.show_settings(nil)
    undo

    assert_equal "Bakery", setting(0, "Name").string_value
  end

  # Fills in the last line of a recipe.
  def add_line(sheet, name, amount, unit = nil)
    row = sheet.lines.rows.last
    type(row.name, name)
    type(row.unit, unit) if unit
    type(row.amount, amount)
  end

  def test_a_flavor_is_added_with_what_a_tier_takes
    recipes = room("Recipes")
    recipes.new_flavor(nil)
    sheet = recipes.sheet
    type(sheet.name, "Pistachio")
    add_line(sheet, "Sugar", "8 oz")
    add_line(sheet, "Pistachio Paste", "1 1/2", "cup")

    assert_equal 3, sheet.lines.rows.size
    sheet.contains.tokens.object_value = ["nuts"]
    sheet.method.string = "Grind them\n\nFold them in"
    sheet.sheet.window.content_view.layout_subtree_if_needed

    assert_operator sheet.method.frame.size.width, :>, 300
    sheet.sheet.finish(nil)

    assert_equal [["Nuts"], { "sugar" => 0.5, records.shelves.pantry["Pistachio Paste"].id => 1.5 }, ["Grind them", "Fold them in"]], OnRecord.flavor(records, "Pistachio").then { |flavor| [flavor.contains, flavor.takes, flavor.method] }
    assert_equal ["cup", nil], records.shelves.pantry["Pistachio Paste"].then { |one| [one.unit, one.contains] }
    recipes.table.choose(OnRecord.flavor(records, "Pistachio").id)

    assert find(recipes.card.view, Step::NSTextField) { |label| label.string_value.include?("2. Fold them in") }
    recipes.drop_flavor(nil)

    refute_includes records.flavors.all.map(&:name), "Pistachio"
  end

  def test_the_fields_of_the_oven_say_how_the_next_cake_bakes
    fields = room("Oven").program.fields
    set = ->(kind, text) { fields.fetch(kind).control.then { |field| (field.string_value = text) && use(field) } }
    set.call("Bake", "55")
    set.call("Cool", "")
    set.call("Preheat", "hot")

    assert_equal [["Preheat", 350], ["Bake", 55]], OnRecord.oven(records).phases.map { |phase| [phase.kind, phase.amount] }
    assert_equal "350", fields.fetch("Preheat").control.string_value
    end_act
    set.call("Bake", "60")
    undo

    assert_equal "55", fields.fetch("Bake").control.string_value
  end

  def test_a_customer_is_put_right_and_their_orders_are_found
    customers = room("Customers")
    customers.table.choose(records.orders.all.find { |order| order.customer.name == "Imogen Vale" }.customer.id)
    customers.edit_customer(nil)
    type(customers.sheet.name, "Imogen Vail")
    customers.sheet.sheet.finish(nil)
    customers.show_customer_orders(nil)

    assert_equal ["All Orders", 2], [main.window.subtitle, orders.table.number_of_rows]
  end

  def test_somebody_who_asks_to_be_forgotten_is_and_nothing_undoes_it
    Dir.mktmpdir do |path|
      keeper = Bakery::Keeper.new(path)
      safekeeping = safekeeping_of(keeper)
      house = safekeeping.open
      records = keeper.records
      asked = nil
      office = MacOS::Office.new(house, safekeeping.history, MacOS::Forgetful.new, safekeeping:, ask: ->(title, *) { (asked = title) && 1 })
      office.set_up
      house.form(OnRecord.order(records, 3).id).first.notes("Call first")
      office.forget(OnRecord.order(records, 3).customer.id)

      assert_equal ["Tobias Marsh Has a Cake to Come", "Tobias Marsh"], [asked, OnRecord.order(records, 3).customer.name]
      house.order(OnRecord.order(records, 3).id).first.cancel
      office.forget(OnRecord.order(records, 3).customer.id)

      assert_equal ["Forget Tobias Marsh?", "Forgotten Customer", "", false], [asked, OnRecord.order(records, 3).customer.name, OnRecord.order(records, 3).notes, office.desk.history.manager.can_undo?]
    ensure
      office.status_item.remove if office
      keeper&.close
    end
  end

  def test_a_customer_pays_a_part_and_gets_some_back
    desk.select("sample-3")
    payment = form("Payment")
    amount = find(payment, MacOS::NumberField) { |field| field.accessibility_label == "Amount in dollars" }
    pay = find(payment, Step::NSComboButton)

    assert_equal ["85", "Take Payment"], [amount.text, pay.title]
    amount.string_value = "40.50"
    use(pay)

    assert_equal ["$85, $44.50 owed", "44.5"], [Bakery::Words.payment(order), amount.text]
    use(pay)

    assert_equal ["Give Back", ""], [pay.title, amount.text]
    amount.string_value = "$10"
    use(pay)

    assert_equal "$85, $10 owed", Bakery::Words.payment(order)
  end

  def test_a_canceled_order_can_be_read_settled_and_taken_up_again
    desk.select("sample-1")
    choose("Order", "cancelOrder:")
    main.go_to("Canceled")

    assert_equal [1, "$68, paid"], [orders.table.number_of_rows, Bakery::Words.payment(order)]
    refute find(form("Cake"), Step::NSStepper).enabled?
    fee = all(form("Payment"), MacOS::NumberField).find { |field| field.accessibility_label == "Fee for the work" }
    fee.string_value = "20"
    use(fee)

    assert_equal "$20, $48 to give back", Bakery::Words.payment(order)
    choose("Order", "cancelOrder:")

    assert OnRecord.stands?(records, 1)
    assert_predicate orders.table, :hidden?
  end

  def test_the_flavors_are_in_a_menu_and_the_last_one_stays
    desk.select("sample-3")
    menu = all(form("Cake"), Step::NSPopUpButton).find(&:pulls_down?)
    2.times { menu.select_item_with_title("Lemon") || use(menu) }

    assert_equal ["Chocolate"], order.cake.flavors
    menu.select_item_with_title("Chocolate")
    use(menu)

    assert_equal ["Chocolate"], order.cake.flavors
  end

  def test_a_flavor_that_the_bakery_lacks_is_added_from_an_order
    window = new_order
    flavors = find(form("Cake", window.form), Step::NSTokenField)
    flavors.object_value = %w[Vanilla Plum]
    use(flavors)
    sheet = window.form.fields(:cake).sheet

    assert_equal "Plum", sheet.name.text
    add_line(sheet, "Flour", "1")
    sheet.sheet.finish(nil)

    assert_equal [%w[Vanilla Plum], { "flour" => 1 }], [filled(window).flavors.chosen, OnRecord.flavor(records, "Plum").takes]
    menu = all(form("Cake", window.form), Step::NSPopUpButton).find(&:pulls_down?)

    assert_equal "New Flavor…", menu.item_titles.to_a.last
  end

  def test_two_customers_of_one_name_are_told_apart_by_their_phones
    OrderParts.take(records, history: desk.history).call(customer: Bakery::Customer.new(name: "Imogen Vale", phone: "555-0199"), allergy_free: true)
    desk.select("sample-3")
    name = find(form("Customer"), Step::NSComboBox)

    offered = name.data_source

    assert_includes Array.new(offered.number_of_items_in_combo_box(name)) { |index| offered.combo_box(name, object_value_for_item_at_index: index) }, "Imogen Vale, 555-0101"
    assert_equal ["imogen Vale, 555-0101", nil], ["imo", "Nobody"].map { |typed| offered.combo_box(name, completed_string: typed) }
    name.string_value = "Imogen Vale, 555-0199"
    use(name)

    assert_equal ["Imogen Vale", "555-0199"], [name.string_value, order.customer.phone]
  end

  def test_the_next_step_of_an_order_is_a_button_in_words
    desk.select("sample-3")
    APP.front = main.window
    find(main.form.view, Step::NSButton) { |button| button.title == "Put in Oven" }.perform_click(nil)

    assert find(main.form.view, Step::NSButton) { |button| button.title == "Take out of Oven" }
  end

  def test_a_cake_that_nobody_paid_for_is_handed_over_only_after_a_question
    asked = []
    @office.instance_variable_set(:@ask, ->(title, _text, *buttons) { (asked << [title, *buttons]) && buttons.index("Not Now") })
    desk.select("sample-3")
    4.times { choose("Order", "advanceOrder:") }

    assert_equal [["Tobias Marsh has yet to pay $85.", "Paid, Hand Over", "Hand Over Unpaid", "Not Now"]], asked
    assert_equal "Ready", order.stage.name
    @office.instance_variable_set(:@ask, ->(*) { 0 })
    choose("Order", "advanceOrder:")

    assert_equal ["Handed Over", true], [order.stage.name, order.paid]
  end

  def test_the_sheet_of_the_day_is_written_where_somebody_asked
    Dir.mktmpdir do |folder|
      path = File.join(folder, "sheet.txt")
      MacOS::Paper.new(main.window, "Baking", Looking.at(desk.house.plan_sheet).lines).write(path)

      assert_includes File.read(path), "Tobias Marsh, 1 tier, Chocolate"
    end
  end

  def test_a_pdf_gets_the_name_of_what_is_on_it
    MacOS::Paper.new(main.window, "Order 8", Looking.at(desk.house.plan_sheet).lines).export_pdf
    panel = main.window.attached_sheet

    assert_equal "Order 8", panel.name_field_string_value
  ensure
    main.window.end_sheet(panel) if panel
  end

  # As it is to be on the cake, and on the color of its icing.
  def test_a_page_shows_the_message_in_its_looks
    lettering = Bakery::Lettering.of([["Sorry I ", {}], ["Forgot", { "color" => [1.0, 0.0, 0.0], "size" => 2.0 }]], "Sorry I Forgot")
    OrderParts::OneOrder.new(records, OnRecord.order(records, 3).id, history: Bakery::UndoHistory.new).change_cake(lettering:)
    page = MacOS::Paper.new(main.window, "Baking", Looking.at(desk.house.plan_sheet).lines).send(:page).text_storage
    place = page.string.to_s.index("Forgot")
    plain, large = [place - 1, place].map { |at| page.attributes_at_index(at, effective_range: nil) }

    assert_in_delta 2.0, large[Step::NSFontAttributeName].point_size / plain[Step::NSFontAttributeName].point_size
    assert_in_delta 1.0, large[Step::NSForegroundColorAttributeName].red_component
    assert_in_delta OnRecord.order(records, 3).cake.icing.red, plain[Step::NSBackgroundColorAttributeName].red_component, 0.01
  end

  def test_the_sheet_of_the_day_is_a_pdf
    Dir.mktmpdir do |folder|
      path = File.join(folder, "sheet.pdf")
      MacOS::Paper.new(main.window, "Baking", Looking.at(desk.house.plan_sheet).lines).write_pdf(path)

      assert_includes File.binread(path, 5), "%PDF"
    end
  end

  def test_each_tab_of_the_form_is_as_wide_as_the_others
    form = MacOS::OrderForm.new(desk)
    form.view.frame_size = Step::CGSize[340, 700]
    widths = %w[Cake Customer Payment].map do |tab|
      form(tab, form)
      form.view.layout_subtree_if_needed
      form.tabs.view.frame.size.width
    end

    assert_equal [312.0] * 3, widths
  end

  def test_a_paper_is_for_what_somebody_looks_at
    desk.select("sample-3")
    main.go_to("This Week")

    assert_equal "Order 3: Tobias Marsh", main.send(:paper_text).lines(chomp: true).first
    main.go_to("Week")

    assert_includes main.send(:paper_text), "7 tiers of 12"
  end

  def test_the_office_is_as_somebody_left_it
    memory = MacOS::Forgetful.new
    memory["room"] = "Pantry"
    memory["orders open"] = %w[sample-7 gone]
    memory["order"] = "sample-3"
    office = office_of(Bakery::Sample.records, memory)
    office.application_did_finish_launching(nil)

    assert_equal ["Pantry", ["Lucian Thorn"], nil], [office.main_window.window.subtitle, office.order_windows.map { |window| window.window.title }, office.desk.selected]
    office.main_window.go_to("This Week")

    assert_equal 3, OnRecord.order(records, office.desk.selected).number
    office.order_windows.first.window.close

    assert_empty memory["orders open"]
  ensure
    office.status_item.remove if office
  end

  def test_what_voice_over_says_of_a_cake_and_of_a_day
    assert_equal "A round cake with 1 tier of Chocolate, that says Sorry I Forgot", open(3).cake.accessibility_label
    week = room("Week")
    path = Step::NSIndexPath.index_path_for_item(1, in_section: 0)

    day = week.collection_view(week.days, item_for_represented_object_at_index_path: path).view

    assert_match(/12 tiers of 12, full/, day.accessibility_label)
    assert_empty day.accessibility_children.to_a
  end

  # The controls below a view that somebody can use, and see.
  def usable(view) = all(view, Step::NSControl).select { |one| one.enabled? && !one.hidden_or_has_hidden_ancestor? && (one.is_a?(Step::NSButton) || one.is_a?(Step::NSStepper) || one.is_a?(Step::NSSlider) || one.is_a?(Step::NSColorWell) || one.is_a?(Step::NSDatePicker) || (one.is_a?(Step::NSTextField) && one.editable?)) }

  def test_whoever_may_only_look_finds_nothing_in_the_menus_that_would_change_something
    APP.front = main.window
    may_change(false)
    { "This Week" => -> { orders.table.choose("sample-3") }, "Pantry" => -> { shelf("Flour") }, "Recipes" => -> { room("Recipes").table.choose("lemon") }, "Customers" => -> { room("Customers").table.choose(OnRecord.order(records, 3).customer.id) },
      "Showpieces" => -> { room("Showpieces").choose("sample-1") }, "Week" => -> { room("Week") } }.each do |name, choose|
      main.go_to(name)
      choose.call
      main.window.make_first_responder(main.sidebar.outline)
      menus = %w[Order Customer Kitchen Showpiece File Format].to_h { |menu| [menu, APP.main_menu.item_with_title(menu).submenu.tap(&:update).item_array.to_a.reject(&:separator_item?).select(&:enabled?).map(&:action)] }

      assert_empty menus.values.flatten.select { |act| MacOS::Menus.presenter.changes?(act) }, name
    end
    room("Customers").table.choose(OnRecord.order(records, 3).customer.id)

    assert_equal ["Show Orders"], enabled("Customer")
  end

  # What a screen shows is there as before, and what would change it is off.
  def test_whoever_may_only_look_can_use_nothing_beside_a_list_either
    may_change(false)
    { "Pantry" => "Flour", "Recipes" => "Lemon", "Customers" => "Imogen Vale", "Oven" => nil }.each do |name, thing|
      room = room(name)
      room.table.then { |table| table.choose((0...table.number_of_rows).map { |row| table.send(:instance_variable_get, :@shown)[row] }.find { |one| one.name == thing }.id) } if thing
      left = [room, *(room.card if thing)].flat_map { |one| usable(one.view) }

      assert_equal(name == "Customers" ? ["Show Orders"] : [], left.map { |one| one.is_a?(Step::NSButton) ? one.title : one.class.name }, name)
    end
    pantry = shelf("Flour")
    APP.front = main.window
    main.window.make_first_responder(pantry.table)
    pantry.table.key_down(key("\r"))

    assert_nil pantry.sheet
    may_change(true)
    pantry.table.key_down(key("\r"))

    refute_nil pantry.sheet
  end

  def test_an_order_says_why_somebody_who_may_only_look_can_not_change_it
    desk.select("sample-3")
    may_change(false)

    assert says?(main.form, "You can look at this bakery, and not change it.")
    %w[Customer Cake Payment].each { |tab| assert_empty usable(form(tab)), tab }
    cake = open(3).cake

    refute_predicate cake, :accepts_first_responder
    assert_equal Step::NSDragOperationNone, cake.dragging_entered(nil)
    may_change(true)

    refute says?(main.form, "not change it")
    refute_empty usable(form("Cake"))
    assert_predicate cake, :accepts_first_responder
  end

  def test_whoever_may_only_look_can_drop_nothing
    may_change(false)
    sidebar = main.sidebar
    order = Dragging.of(MacOS::Carrying.pick_up(Looking.at(desk.house.order("sample-3")).line))
    day = room("Week")
    asked = Step::Pointer.new(:long)

    assert_equal [Step::NSDragOperationNone] * 2, [["Oven", order], ["Today", Dragging.of(MacOS::Carrying.pick_up_cake("sample-5"))]].map { |item, drag| sidebar.outline_view(sidebar.outline, validate_drop: drag, proposed_item: item, proposed_child_index: -1) }
    assert_equal Step::NSDragOperationNone, day.collection_view(day.days, validate_drop: order, proposed_index_path: [nil], drop_operation: asked)
    may_change(true)

    assert_equal Step::NSDragOperationMove, day.collection_view(day.days, validate_drop: order, proposed_index_path: [nil], drop_operation: asked)
  end

  def test_the_settings_say_why_somebody_who_may_only_look_can_not_change_them
    @office.show_settings(nil)
    panes = @office.settings.tabs.child_view_controllers.to_a.first(2)
    prices = Looking.at(desk.house.settings).about_prices

    assert(panes.last.then { |pane| says?(pane, prices) })
    may_change(false)
    panes.each do |pane|
      assert_empty usable(pane.view)
      assert says?(pane, "Its owner can let you change it.")
    end
    may_change(true)

    assert says?(panes.last, prices)
    refute_empty usable(panes.first.view)
  end

  # Stands as a test says.
  class FakeSharing
    attr_reader :told

    def initialize(kind) = (@kind = kind) && @told = []
    def standing = Bakery::Sharing::Standing.new(kind: @kind, waiting: 2, stuck: 0, orders: 0)
    def watch(&block) = @watcher = block
    def look_again(at_once: false) = told << at_once
    def go_ahead = told << :go_ahead
    def seen = told << :seen

    def kind=(kind)
      @kind = kind
      @watcher.call(standing)
    end
  end

  def test_the_foot_of_the_sidebar_says_how_the_sharing_stands
    sharing = FakeSharing.new(:leaving)
    line = MacOS::SharingNews.line(Bakery::Around.sharing(BakeryParts.share(records, sharing), Bakery::Presenters::Mac.new), @office).view.subviews.first_object

    assert_equal ["Sharing", "iCloud: Sharing"], [line.title, line.accessibility_label]
    assert_match(/\A2 changes are kept here/, line.tool_tip)
    sharing.kind = :full

    assert_equal "Your iCloud Storage Is Full", line.title
    assert_equal ["showSharing:", @office], [line.action, line.target]
  end

  def test_what_somebody_has_to_see_of_the_sharing_is_at_the_top_too
    sharing = FakeSharing.new(:leaving)
    banner = MacOS::SharingNews.banner(Bakery::Around.sharing(BakeryParts.share(records, sharing), Bakery::Presenters::Mac.new), @office)

    assert_predicate banner, :hidden?
    %i[full arriving].each do |kind|
      sharing.kind = kind

      refute_predicate banner, :hidden?
    end
    sharing.kind = :shared

    assert_predicate banner, :hidden?
    may_change(false)
    sharing.kind = :unreachable

    refute_predicate banner, :hidden?
    assert_equal "You Can Only Look at This Bakery", banner.view.subviews.first_object.title
  end

  def test_return_chooses_neither_cancel_nor_what_nobody_can_undo
    alert = MacOS.alert("Forget Wren?", "", ["Cancel", "Forget Customer"])

    assert_equal [["Forget Customer", ""], ["Cancel", "\e"]], alert.buttons.to_a.map { |button| [button.title, button.key_equivalent] }
    assert_equal ["OK", "\r"], MacOS.alert("There is no copy.", "", ["OK"]).buttons.first_object.then { |button| [button.title, button.key_equivalent] }
  end

  def test_the_settings_have_what_an_owner_can_choose_and_ask_first
    sharing = FakeSharing.new(:shared)
    share = Bakery::Around.sharing(BakeryParts.share(records, sharing), Bakery::Presenters::Mac.new)
    answers = [0, 1]
    asked = []
    settings = MacOS::Settings.new(desk, @office.status_item, share:, ask: ->(title, _text, *buttons) { (asked << [title, *buttons]) && answers.shift })
    settings.show(nil, "iCloud")
    pane = settings.tabs.tab_view_items.to_a.last.view_controller.view
    button = find(pane, Step::NSButton)

    assert_predicate button, :hidden?
    sharing.kind = :removed

    refute_predicate button, :hidden?
    2.times { button.perform_click(nil) }

    assert_equal [["Your Bakery Was Deleted from iCloud", "Cancel", "Share It Again"]] * 2, asked
    assert_equal [:go_ahead], sharing.told
    settings.window.close
  end

  bug "\"Cakery Needs an Update\" that somebody has read in Settings > iCloud on a Mac doesn't count as heard",
      :test_news_of_an_update_that_somebody_opens_in_the_settings_is_heard
  def test_news_of_an_update_that_somebody_opens_in_the_settings_is_heard
    sharing = FakeSharing.new(:strange)
    share = Bakery::Around.sharing(BakeryParts.share(records, sharing), Bakery::Presenters::Mac.new)
    settings = MacOS::Settings.new(desk, @office.status_item, share:, ask: ->(*) { 0 })
    settings.show(nil)
    settings.tabs.show_pane("iCloud")

    assert_equal "Cakery Needs an Update", settings.tabs.tab_view_items.to_a.last.view_controller.view.then { |pane| find(pane, Step::NSTextField).string_value }
    assert_includes sharing.told, :seen
  ensure
    settings&.window&.close
  end

  def test_an_office_that_can_not_share_says_nothing_of_it
    assert_equal %w[Bakery Prices Office Notifications], @office.settings.tabs.tab_view_items.to_a.map(&:label)
    assert_nil @office.share
  end

  def test_a_mac_that_is_set_up_second_shows_the_bakery_that_there_is
    Dir.mktmpdir do |place|
      icloud = FakeCloud.new
      questions = 0
      ask = ->(*) { (questions += 1) && 1 }
      here, there = %w[First Second].map { |name| Bakery::Keeper.new(File.join(place, name), cloud: FakeCloud::OfAnApp.new(icloud, "ada")) }
      first, second = [here, there].map { |keeper| safekeeping_of(keeper, ask:) }
      first.open
      OrderParts.take(here.records, history: FakeHistory.new).call(customer: Bakery::Customer.new(name: "Ansel Birch"), allergy_free: true)
      Step.cf_run_loop_run_in_mode(Step::KCFRunLoopDefaultMode, 0.1, false)
      second.open
      records = there.records
      Step.cf_run_loop_run_in_mode(Step::KCFRunLoopDefaultMode, 0.1, false)

      assert_equal [1, ["Ansel Birch"], "Everything Is Shared"], [questions, records.orders.all.map { |order| order.customer.name }, Looking.at(second.share).news.title]
    ensure
      [here, there].each { |keeper| keeper&.close }
    end
  end

  # The office of Wren, who has a bakery with an order in it, beside that of Ada, through an iCloud of
  # the test's. `asked` has what the app asked or said, and `answers` what to choose, by the button.
  Wren = Struct.new(:cloud, :ada, :invitations, :safekeeping, :office, :asked, :answers) do
    # Lets the app go on until the block says that something is so. A busy Mac takes its time.
    def once = Watch.await { Step.cf_run_loop_run_in_mode(Step::KCFRunLoopDefaultMode, 0.05, false) && yield }
    def names = office.main_window.room("Orders").table.then { |table| (0...table.number_of_rows).map { |row| table.view_at_column(0, row:, make_if_necessary: true).text_field.string_value } }
    def invitation(may = :change) = FakeCloud::Invitations::Invitation.new("ada", "Ada’s Bakery", may)

    # As macOS hands the app an invitation that somebody opened.
    def open_invitation(may = :change)
      before = asked.size
      APP.delegate.application(APP, user_did_accept_cloud_kit_share_with_metadata: invitation(may))
      once { names == ["Ansel Birch"] || asked.size > before }
    end

    # iCloud has news for the app, which hears it as it looks.
    def look = office.share.first.look_again(at_once: true)

    def file_menu = APP.main_menu.item_with_title("File").submenu
    def places = file_menu.item_with_title("Go to Bakery").then { |item| item.hidden? ? [] : item.submenu.item_array.to_a.map { |one| [one.title, one.state == Step::NSControlStateValueOn] } }
  end

  # Opens it, and gives a Wren to the block. Without `begun`, Wren has no bakery yet, and this is the
  # first start of the app.
  def office_of_wren(begun: true)
    Dir.mktmpdir do |place|
      cloud = FakeCloud.new
      ada = SharingDevice.new(cloud, File.join(place, "Ada")).begin
      ada.take_order("Ansel Birch")
      ada.run
      keeper = Bakery::Keeper.new(File.join(place, "Wren"))
      if begun
        BakeryParts.beginning(keeper.records).call
        OrderParts.take(keeper.records, history: FakeHistory.new).call(customer: Bakery::Customer.new(name: "Lucian Marsh"), allergy_free: true)
      end
      keeper.close
      bakeries = Bakery::Bakeries.new(File.join(place, "Wren")) { |membership| FakeCloud::OfAnApp.new(cloud, "wren", host: membership&.owner) }
      wren = Wren.new(cloud, ada, FakeCloud::Invitations.new(cloud, "wren"), nil, nil, [], [])
      bakery = Bakery::OpenBakery.new(bakeries.keeper, sample: ->(_) {}, bakeries:, invitations: wren.invitations)
      ask = lambda do |title, text, *buttons|
        wren.asked << [title, text]
        answer = wren.answers.shift
        answer.respond_to?(:call) ? answer.call : buttons.index(answer || "OK")
      end
      wren.safekeeping = MacOS::Safekeeping.new(Bakery::Opening.new(bakery, reachable: true, presenters: Bakery::Presenters::Mac.new), ask:, invitations: wren.invitations)
      yield wren
    ensure
      wren&.office&.then { |office| office.status_item.remove }
      APP.windows.to_a.each { |window| window.order_out(nil) }
      ada&.folder&.close
      bakery&.keeper&.close
    end
  end

  # The same once the office is there.
  def in_the_office_of_wren
    office_of_wren do |wren|
      wren.office = APP.delegate = MacOS::Office.new(wren.safekeeping.open, wren.safekeeping.history, MacOS::Forgetful.new, safekeeping: wren.safekeeping, ask: ->(*) { 0 })
      wren.office.application_did_finish_launching(nil)
      wren.office.main_window.go_to("All Orders")
      wren.once { wren.names.any? && Looking.at(wren.office.share).news.title == "Everything Is Shared" }
      yield wren
    end
  end

  def test_whoever_opens_an_invitation_goes_to_that_bakery_and_back_to_theirs
    in_the_office_of_wren do |wren|
      assert_equal [["Lucian Marsh"], [], []], [wren.names, wren.places, wren.asked]
      wren.open_invitation

      assert_equal [["Ansel Birch"], [["Bakery", false], ["Ada’s Bakery", true]]], [wren.names, wren.places]
      chooser = find(wren.office.main_window.sidebar.parent_view_controller.split_view, Step::NSPopUpButton) { |one| one.accessibility_label == "Bakery" }

      assert_equal ["Ada’s Bakery", %w[makeCopy: bringBackCopy:]], [chooser.title_of_selected_item, %w[makeCopy: bringBackCopy:].reject { |action| wren.office.validate_menu_item(item("File", action)) }]
      APP.send_action("goToBakery:", to: nil, from: wren.file_menu.item_with_title("Go to Bakery").submenu.item_at_index(0))
      wren.once { wren.names == ["Lucian Marsh"] }

      assert_equal ["Lucian Marsh"], wren.names
      assert wren.office.validate_menu_item(item("File", "makeCopy:"))
      assert_empty wren.asked
    end
  end

  # What a guest does there has their name, so they are asked for it once they are in.
  def test_whoever_joins_a_bakery_says_what_the_others_call_them
    in_the_office_of_wren do |wren|
      wren.open_invitation
      settings = wren.office.settings
      pane = settings.tabs.tab_view_items.to_a.last
      wren.once { settings.window.visible? && says?(pane.view_controller, "Owner") }

      assert_equal ["People", true], [pane.label, settings.window.visible?]
      assert says?(pane.view_controller, "Owner")
      name = find(pane.view_controller.view, MacOS::TextField)
      (name.string_value = "Wren Vale") && use(name)
      wren.once { wren.ada.look && wren.ada.records.staff.people["wren"].name == "Wren Vale" }

      assert_equal "Wren Vale", wren.ada.records.staff.people["wren"].name
      wren.office.go_to_bakery(wren.file_menu.item_with_title("Go to Bakery").submenu.item_at_index(0))
      wren.open_invitation(:look)

      refute_predicate wren.office.settings.window, :visible?
      assert find(wren.office.settings.tabs.tab_view_items.to_a.last.view_controller.view, MacOS::TextField).hidden_or_has_hidden_ancestor?
    end
  end

  def test_whoever_is_taken_out_of_a_bakery_is_told_and_finds_theirs
    in_the_office_of_wren do |wren|
      wren.open_invitation
      wren.cloud.let_in("ada", "wren", nil)
      wren.look
      wren.once { wren.asked.any? }

      assert_equal [["Lucian Marsh"], [], ["You’re No Longer in “Ada’s Bakery”"]], [wren.names, wren.places, wren.asked.map(&:first)]
    end
  end

  def test_whoever_is_taken_out_and_has_no_bakery_hears_that_before_they_are_asked_to_begin_one
    office_of_wren(begun: false) do |wren|
      opening = APP.delegate = MacOS::Opening.new(wren.safekeeping, MacOS::Forgetful.new)
      opening.application(APP, user_did_accept_cloud_kit_share_with_metadata: wren.invitation)
      opening.application_did_finish_launching(nil)
      wren.office = APP.delegate
      wren.once { Looking.at(wren.office.share).news.title == "Everything Is Shared" }
      wren.answers.push("OK", "Begin Empty")
      wren.cloud.let_in("ada", "wren", nil)
      wren.look
      wren.once { wren.asked.size > 1 }

      assert_equal ["You’re No Longer in “Ada’s Bakery”", "Welcome to Your Bakery"], wren.asked.map(&:first)
    end
  end

  def test_whoever_may_only_look_by_now_is_told
    in_the_office_of_wren do |wren|
      wren.open_invitation
      wren.cloud.let_in("ada", "wren", :look)
      wren.look
      wren.once { !wren.office.desk.allows?("newOrder:") }

      refute wren.office.desk.allows?("newOrder:")
      assert_equal ["Ansel Birch"], wren.names
    end
  end

  def test_leaving_a_bakery_asks_first
    in_the_office_of_wren do |wren|
      wren.open_invitation
      wren.answers.push("Cancel", "Leave Bakery")
      leave = -> { find(wren.office.settings.tabs.tab_view_items.to_a.last.view_controller.view, Step::NSButton) { |button| button.title == "Leave Bakery…" }.perform_click(nil) }
      leave.call

      assert_equal ["Ansel Birch"], wren.names
      leave.call
      wren.once { wren.names == ["Lucian Marsh"] }

      assert_equal [["Lucian Marsh"], ["Leave “Ada’s Bakery”?"] * 2, nil], [wren.names, wren.asked.map(&:first), wren.cloud.may("ada", "wren")]
    end
  end

  # The item with the system's Collaboration button, or nil in a toolbar without one.
  def together(window = main.window) = window.toolbar.items.to_a.find { |item| item.item_identifier == "together" }
  def button_of(item) = find(item.view, Step::NSButton)
  # The popover that the button opened, once it is there.
  def popover
    shown = nil
    Watch.await { Step.cf_run_loop_run_in_mode(Step::KCFRunLoopDefaultMode, 0.05, false) && shown = APP.windows.to_a.find { |one| one.visible? && find(one.content_view, Step::NSButton) { |button| button.title == "People in the Bakery…" } } }
    shown.content_view
  end

  # What the popover says, with the system's words under its ways to write and to call.
  def said_in_popover = all(popover, Step::NSTextField).map(&:string_value)
  def said_of_people = said_in_popover - %w[message audio video]

  def test_the_toolbar_shows_who_else_is_in_the_bakery_as_soon_as_somebody_is
    in_the_office_of_wren do |wren|
      item = together(wren.office.main_window.window)
      names = wren.office.main_window.window.toolbar.items.to_a.map(&:item_identifier).to_a

      assert_equal [true, names.index("share") - 1], [item.hidden?, names.index("together")]
      assert_empty wren.invitations.places
      wren.cloud.let_in("wren", "ada", :look)
      wren.look
      wren.once { !item.hidden? }

      assert_instance_of Step::SWCollaborationView, item.view
      assert_equal ["2", "People in the Bakery", [nil]], [find(item.view, Step::NSTextField).string_value, item.menu_form_representation.title, wren.invitations.places.uniq]
      button_of(item).perform_click(nil)

      # There are no ways to write to anybody without a share, which the system would offer all the same.
      assert_equal ["You", "Owner", "Somebody without a name yet", "Can only look"], said_in_popover
      # The popover stays while a name comes.
      view = item.view
      BakeryParts.name_people(wren.safekeeping.instance_variable_get(:@opening).instance_variable_get(:@bakery).records).call("ada" => "Ada Birch")
      wren.once { said_of_people.include?("Ada Birch") }

      assert_equal [["You", "Owner", "Ada Birch", "Can only look"], view], [said_of_people, item.view]
      find(popover, Step::NSButton) { |button| button.title == "People in the Bakery…" }.perform_click(nil)

      assert_equal "People", wren.office.settings.tabs.tab_view_items.to_a[wren.office.settings.tabs.selected_tab_view_item_index].label
      assert_predicate wren.office.settings.window, :visible?
      wren.cloud.let_in("wren", "ada", nil)
      wren.look
      wren.once { item.hidden? }

      assert_predicate item, :hidden?
    end
  end

  # Somebody who can't see the screen hears what the button is.
  def test_the_collaboration_button_has_a_name
    in_the_office_of_wren do |wren|
      wren.open_invitation
      buttons = MacOS::Build.within(together(wren.office.main_window.window).view, Step::NSAccessibilityButtonRole)

      assert_equal ["People in the Bakery, 2"], buttons.map { |button| button.accessibility_label.to_s }
    end
  end

  # A guest is never alone there, also before iCloud says who is in it.
  def test_a_guest_sees_whose_bakery_they_are_in_from_the_start
    in_the_office_of_wren do |wren|
      wren.open_invitation
      item = together(wren.office.main_window.window)

      refute_predicate item, :hidden?
      assert_includes wren.invitations.places, %w[Bakery ada]
      button_of(item).perform_click(nil)

      assert_equal ["You", "Can change the bakery", "Somebody without a name yet", "Owner"], said_of_people
    end
  end

  # The system knows by the share whom to write to, and takes one only for a view that it makes.
  def test_the_button_gets_the_share_once_icloud_has_given_it
    in_the_office_of_wren do |wren|
      wren.open_invitation
      item = together(wren.office.main_window.window)
      before = item.view
      wren.invitations.provider = Step::NSItemProvider.alloc.init_with_object("what stands for a share")
      wren.office.share.first.look_again(at_once: true)
      wren.cloud.let_in("ada", "wren", :look)
      wren.look
      wren.once { item.view != before }
      asked = wren.invitations.places.size
      after = item.view
      3.times { wren.look && Step.cf_run_loop_run_in_mode(Step::KCFRunLoopDefaultMode, 0.05, false) }

      refute_equal before, after
      assert_equal [after, asked], [item.view, wren.invitations.places.size]
    end
  end

  # Whoever reads who is there isn't sent away by it, nor by a name that comes.
  def test_news_of_others_shows_in_the_open_popover_and_closes_nothing
    in_the_office_of_wren do |wren|
      wren.invitations.provider = Step::NSItemProvider.alloc.init_with_object("what stands for a share")
      item = together(wren.office.main_window.window)
      wren.cloud.let_in("wren", "ada", :look)
      wren.look
      wren.once { !item.hidden? }
      view = item.view
      button_of(item).perform_click(nil)

      assert_includes said_in_popover, "message"
      rows = -> { all(popover, Step::NSTextField).select { |label| said_of_people.include?(label.string_value) } }
      before = rows.call
      wren.cloud.let_in("wren", "ada", :change)
      wren.cloud.let_in("wren", "fern", :look)
      wren.look
      wren.once { said_of_people.size > 4 }

      assert_equal ["You", "Owner", "Somebody without a name yet", "Can change the bakery", "Somebody without a name yet", "Can only look"], said_of_people
      assert_equal [before, view, "3"], [rows.call.first(4), item.view, find(view, Step::NSTextField).string_value]
      wren.cloud.let_in("wren", "ada", nil)
      wren.cloud.let_in("wren", "fern", nil)
      wren.look
      wren.once { said_of_people == %w[You Owner] }

      refute_predicate item, :hidden?
      view.dismiss_popover(nil)
      wren.once { item.hidden? }

      assert_predicate item, :hidden?
    end
  end

  # The way to the settings stays within reach below them.
  def test_a_popover_with_many_people_is_no_higher_than_the_screen
    in_the_office_of_wren do |wren|
      45.times { |at| wren.cloud.let_in("wren", "ada#{at}", :look) }
      wren.look
      wren.once { together(wren.office.main_window.window) && !together(wren.office.main_window.window).hidden? }
      button_of(together(wren.office.main_window.window)).perform_click(nil)
      shown = popover
      shown.layout_subtree_if_needed
      scroll = find(shown, Step::NSScrollView)

      assert_operator shown.frame.size.height, :<, 500
      assert_equal [0.0, 46 * 2], [scroll.document_visible_rect.origin.y, all(shown, Step::NSTextField).size]
      assert_operator scroll.document_view.frame.size.height, :>, 1000
    end
  end

  # Somebody can take it out, as any other item.
  def test_the_button_can_be_taken_out_of_the_toolbar_and_put_back
    in_the_office_of_wren do |wren|
      wren.open_invitation
      bar = wren.office.main_window.window.toolbar
      at = bar.items.to_a.index(together(wren.office.main_window.window))
      bar.remove_item_at_index(at)
      wren.cloud.let_in("ada", "wren", :look)
      wren.look
      wren.once { !wren.office.desk.allows?("newOrder:") }

      assert_nil together(wren.office.main_window.window)
      bar.insert_item_with_item_identifier("together", at_index: at)
      item = together(wren.office.main_window.window)

      assert_equal [false, "2"], [item.hidden?, find(item.view, Step::NSTextField).string_value]
    end
  end

  def test_the_sheet_that_changes_the_toolbar_offers_the_button_only_where_somebody_can_share
    bar = main.window.toolbar

    refute_includes bar.delegate.toolbar_allowed_item_identifiers(bar), "together"
    in_the_office_of_wren do |wren|
      bar = wren.office.main_window.window.toolbar
      sample = bar.delegate.toolbar(bar, item_for_item_identifier: "together", will_be_inserted_into_toolbar: false)

      assert_includes bar.delegate.toolbar_allowed_item_identifiers(bar), "together"
      assert_equal ["People in the Bakery", false], [sample.label, sample.hidden?]
    end
  end

  # Nobody begins a bakery that they may never want before they see the one that they were invited to.
  def test_an_invitation_that_starts_the_app_takes_the_place_of_beginning_a_bakery
    office_of_wren(begun: false) do |wren|
      opening = APP.delegate = MacOS::Opening.new(wren.safekeeping, MacOS::Forgetful.new)
      wren.answers.push(-> { opening.application(APP, user_did_accept_cloud_kit_share_with_metadata: wren.invitation) && nil })
      opening.application_did_finish_launching(nil)
      wren.office = APP.delegate
      wren.office.main_window.go_to("All Orders")
      wren.once { wren.names.any? }

      assert_equal [["Ansel Birch"], ["Welcome to Your Bakery"]], [wren.names, wren.asked.map(&:first)]
      wren.answers.push("Begin Empty")
      wren.office.go_to_bakery(wren.file_menu.item_with_title("Go to Bakery").submenu.item_at_index(0))

      assert_empty wren.names
      assert_equal ["Welcome to Your Bakery"] * 2, wren.asked.map(&:first)
    end
  end

  def test_an_invitation_that_is_no_good_says_why_and_leaves_somebody_where_they_are
    office_of_wren(begun: false) do |wren|
      opening = APP.delegate = MacOS::Opening.new(wren.safekeeping, MacOS::Forgetful.new)
      opening.application(APP, user_did_accept_cloud_kit_share_with_metadata: wren.invitation)
      wren.invitations.why = :gone
      wren.answers.push("OK", "Begin Empty")
      opening.application_did_finish_launching(nil)
      wren.office = APP.delegate

      assert_equal ["You Aren’t in the Bakery", "Welcome to Your Bakery"], wren.asked.map(&:first)
      wren.open_invitation

      assert_equal ["You Aren’t in the Bakery", []], [wren.asked.last.first, wren.places]
    end
  end

  # An invitation of the system's, without iCloud.
  class NoInvitations
    attr_reader :told
    attr_accessor :found, :trouble

    def initialize = @told = []
    def container = nil
    def share(title) = (told << title) && yield(found, trouble)
    def why(_error) = :too_many
  end

  def test_an_owner_reads_what_an_invitation_shows_before_macos_asks_whom
    in_the_office_of_wren do |wren|
      pane = wren.office.settings.tabs.tab_view_items.to_a.last.view_controller
      invite = find(pane.view, Step::NSButton) { |button| button.title == "Invite People…" }

      assert_predicate invite, :enabled?
      assert says?(pane, "every customer’s name, phone number, and allergies")
      wren.cloud.let_in("wren", "ada", :look)
      wren.look
      wren.once { says?(pane, "Can only look") }

      assert says?(pane, "Can only look")
      assert says?(pane, "If you delete the bakery from iCloud")
      assert_equal "Invite or Take Out…", invite.title
    end
  end

  def test_what_macos_asks_an_owner_opens_at_the_button_and_lets_in_only_whom_they_name
    in_the_office_of_wren do |wren|
      said = []
      invitations = NoInvitations.new
      inviting = MacOS::Inviting.new(invitations, wren.safekeeping.people, wren.office.share) { |notice| said << notice.to_h.values_at(:title, :text) }
      button = Step::NSButton.button_with_title("Invite", target: nil, action: nil)
      invitations.trouble = :later
      inviting.open(button)

      assert_equal [["Bakery"], [["Nobody Was Invited", "iCloud can’t be reached now. Try again in a while."]]], [invitations.told, said]
      edge = Step::Pointer.new(:ulong)
      rect = Step::Pointer.new(Step::CGRect)

      assert_equal button, inviting.anchoring_view_for_sharing_service(nil, show_relative_to_rect: rect, preferred_edge: edge)
      assert_equal [button.bounds.size.width, Step::NSMaxYEdge], [rect[0].size.width, edge[0]]
      assert_equal 0, inviting.options_for_sharing_service(nil, share_provider: nil) & Step::NSCloudKitSharingServiceAllowPublic
      canceled = Step::NSError.error_with_domain(Step::NSCocoaErrorDomain, code: Step::NSUserCancelledError, user_info: nil)
      inviting.sharing_service(nil, did_complete_for_items: [], error: canceled)

      assert_equal 1, said.size
      inviting.sharing_service(nil, did_complete_for_items: [], error: Step::NSError.error_with_domain("CKErrorDomain", code: 29, user_info: nil))

      assert_includes said.last.last, "Take somebody out first"
    end
  end

  def test_an_office_that_can_not_share_has_nobody_to_invite
    assert_equal [true, true], ["People in the Bakery…", "Go to Bakery"].map { |title| APP.main_menu.item_with_title("File").submenu.item_with_title(title).hidden? }
  end

  def test_the_next_pickup_is_in_the_menu_bar
    item = @office.status_item.item

    assert_equal "10:00 AM", item.button.title
    item.menu.perform_action_for_item_at_index(2)

    assert_equal 3, order.number
  end
end
