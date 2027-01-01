# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

# The bakery's screens, made of UIKit's views. Only an app has UIKit, so these tests
# run in one that has this file as its program in place of main.rb.
require "minitest"
require "tmpdir"
require_relative "opened"
require_relative "filled_in"
require_relative "pantry_parts"
require_relative "../lib/main/core"
require_relative "../lib/main/ios"
# The app loads it once somebody asks for their contacts.
require_relative "../lib/screens/ios/contact_choice"
require_relative "../lib/screens/ios/help_pages"
require_relative "../lib/screens/ios/pickup_editing"
require_relative "../lib/screens/ios/calendar_choice"
require_relative "fake_calendars"
require_relative "fake_index"
require_relative "fake_notifications"
require_relative "sharing_device"
require_relative "bakery_parts"
require_relative "order_parts"

# Has each screen open in the app's window, and uses it with the messages that UIKit
# sends for a touch.
class PhoneTest < Minitest::Test
  C = Step

  class << self
    # The window, and what it had as the app opened.
    attr_accessor :window, :first_screen
  end

  def setup
    @raised = []
    Step.unhandled_exception_handler = ->(error) { @raised << error }
    @place = Dir.mktmpdir
    @folder = Bakery::Folder.new(@place)
    Bakery::Sample.visit(@folder.records)
    show(BakeryParts.share(@folder.records, nil))
    wait
  end

  # Puts the bakery on the screen.
  def show(share)
    history = Bakery::UndoHistory.new
    @counter = Bakery::IOS::Counter.new(Bakery::House.new(@folder.records, history:, keeper: BakeryParts::Forgets.new(@folder), share:, presenters: Bakery::Presenters::Phone.new), history)
    self.class.window.root_view_controller = @tabs = Bakery::IOS::Tabs.for(@counter)
  end

  # What UIKit asked, and nothing answered, goes to the handler.
  def teardown
    close
    as_usual
    @folder.close
    FileUtils.rm_rf(@place)

    assert_empty(@raised.map { |error| "#{error.message}\n#{error.backtrace&.first(5)&.join("\n")}" })
  end

  def wait(seconds = 0.4) = C.cf_run_loop_run_in_mode(C::KCFRunLoopDefaultMode, seconds, false)
  def records = @folder.records

  # Closes whatever covers the tabs, which UIKit does in its time.
  def close
    20.times do
      break if @tabs.presented_view_controller.nil?

      @tabs.dismiss_view_controller_animated(false, completion: nil)
      wait
    end
  end

  def order(name) = records.orders.all.find { |order| order.customer.name == name }
  def views(view = @tabs.front.view) = [view, *view.subviews.flat_map { |below| views(below) }]
  def labeled(label) = views.find { |view| view.is_a?(C::UIControl) && view.accessibility_label.to_s == label } || flunk("nothing says #{label}")
  def sheet = @tabs.front.top_view_controller

  def type(label, text)
    labeled(label).text = text
    labeled(label).send_actions_for_control_events(C::UIControlEventEditingChanged)
  end

  def tap(label) = labeled(label).send_actions_for_control_events(C::UIControlEventPrimaryActionTriggered)

  # Whoever has Reduce Motion turned on sees no movement that the app adds. The setting is the device's,
  # so these stand in for both of its answers where the app asks for it.
  def test_an_order_that_moves_on_goes_to_its_new_place_and_with_reduce_motion_is_just_there
    id = order("Imogen Vale").id

    assert_moves_unless_reduced("UICollectionViewListCell position", -> { advance(id) }, -> { @counter.history.manager.undo })
  end

  def test_the_rows_of_a_sheet_make_room_for_a_warning_and_with_reduce_motion_have_it_at_once
    @tabs.new_order
    wait(0.8)
    allergy = -> { filled.allergies.toggle("Milk") || sheet.show }

    assert_moves_unless_reduced("UITableViewCell position", allergy, allergy)
  end

  # A row of a page whose words are what the page shows.
  Saying = Struct.new(:cell) do
    def show(words, large: false)
      content = C::UIListContentConfiguration.cell_configuration
      content.text = words
      cell.content_configuration = content
      nil
    end
  end

  def test_the_rows_of_a_page_take_a_longer_text_and_with_reduce_motion_have_it_at_once
    words = "Short"
    rows = Array.new(3) { Saying.new(C::UITableViewCell.alloc.init_with_style(C::UITableViewCellStyleDefault, reuse_identifier: nil)) }
    page = Bakery::IOS::FormScreen.for(@counter, "Trial", thing: -> { words }) { { "" => rows } }
    @tabs.present(Bakery::IOS::Kit.navigation(page))
    wait(0.8)
    say = ->(more) { -> { (words = more) && page.refresh(nil) } }
    long = "Words that take several lines of a row on any iPhone, so that the rows below it have to make room. " * 2

    assert_moves_unless_reduced("UITableViewCell position", say.(long), say.("Short"))
  end

  def test_a_switch_that_the_app_sets_slides_and_with_reduce_motion_is_just_set
    @tabs.new_order
    wait(0.8)
    sheet.table_view.scroll_to_row_at_index_path(C::NSIndexPath.index_path_for_row(0, in_section: 4), at_scroll_position: C::UITableViewScrollPositionTop, animated: false)
    wait
    paid = ->(on) { -> { (filled.paid = on) && false || sheet.show } }

    assert_moves_unless_reduced("SwitchWellPosition", paid.(true), paid.(false))
  end

  def test_the_bar_above_the_tabs_forms_as_it_comes_and_with_reduce_motion_is_just_there
    skip "An iPad always has it" if Bakery::IOS::Kit.pad?
    id = order("Tobias Marsh").id
    @tabs.selected_index = 3
    wait(0.8)

    assert_moves_unless_reduced("glassBackground", -> { advance(id) }, -> { @counter.history.manager.undo })
  end

  def test_the_cake_comes_closer_to_be_written_on_and_with_reduce_motion_is_just_close
    @tabs.new_order
    wait(0.8)
    cake = views.grep(Bakery::IOS::CakeWriting).first
    far = cake.text.font.point_size

    with_motion(true) do
      cake.stay_close = true

      refute_empty moving(cake.layer)
      wait(0.8)
      cake.stay_close = false
      wait(0.8)
    end

    with_motion(false) do
      cake.stay_close = true

      assert_empty moving(cake.layer)
    end

    assert_operator cake.text.font.point_size, :>, far
  end

  # Does something, and then something else, as a rule the way back. The first brings an animation with
  # `what` in the name of its view's class or its key, and the second, with Reduce Motion, none.
  def assert_moves_unless_reduced(what, move, back)
    wait(0.8)
    with_motion(true) do
      move.call
      wait(0.05)

      seen = moving
      assert seen.any? { |one| one.include?(what) }, "no #{what}, though Reduce Motion is off: #{seen.uniq.join(", ")}"
      wait(1.0)
    end
    with_motion(false) do
      back.call
      wait(0.05)

      assert_empty moving, "something moves with Reduce Motion"
    end
    wait(0.8)
  end

  # What is on its way to another place or size now, or into or out of a blur, by the animations of the
  # window's layers. UIKit's glass keeps some with match in their names, which tie a layer to another.
  def moving(layer = self.class.window.layer)
    here = layer.animation_keys.to_a.map(&:to_s).grep(/position|bounds|transform|glassBackground/i).grep_v(/match/i)
    [*here.map { |key| "#{layer.delegate&.class} #{key}" }, *layer.sublayers.to_a.flat_map { |below| moving(below) }]
  end

  def with_motion(answer)
    asked = Bakery::IOS::Kit.method(:motion?)
    Bakery::IOS::Kit.define_singleton_method(:motion?) { answer }
    yield
  ensure
    Bakery::IOS::Kit.define_singleton_method(:motion?, asked)
  end

  # A screen hears of a change before the manager is told how to undo it.
  def test_the_arrow_says_what_it_takes_back_from_the_first_act_on
    id = order("Tobias Marsh").id
    @tabs.open(id)
    wait(1.0)
    arrow = -> { @tabs.tabs.first_object.view_controller.open_screen.navigation_item.right_bar_button_items.to_a.last }
    said = -> { [arrow.call.enabled?, arrow.call.accessibility_label.to_s, *arrow.call.menu.children.to_a.map { |choice| choice.title.to_s }] }
    advance(id)
    wait

    assert_equal [true, "Undo Put in Oven", "Undo Put in Oven", "Redo"], said.call
    @counter.history.manager.undo
    wait

    assert_equal [true, "Undo", "Undo", "Redo Put in Oven"], said.call
  end

  def test_every_tab_opens
    5.times do |at|
      @tabs.selected_index = at
      wait

      refute_empty views
    end
  end

  # In a narrow window, as an iPhone's always is, UIKit puts the list and what is beside it into one place
  # as the tab opens, and tells of that before the list has its view.
  def test_a_tab_opens_in_a_narrow_window_though_its_list_has_no_view_yet
    narrow do
      show(BakeryParts.share(@folder.records, nil))
      wait

      assert_empty @raised.map(&:message)
      test_every_tab_opens
    end
  end

  def test_the_tabs_get_ready_while_nobody_does_anything
    @tabs.get_ready
    8.times { wait }

    assert(@tabs.tabs.to_a.all? { |tab| tab.view_controller.view_loaded? })
    test_every_tab_opens
  end

  def test_a_cake_goes_on_from_its_row
    tap("Finish Decorating, Imogen Vale")
    wait

    assert_equal Bakery::Stage::READY, order("Imogen Vale").stage
  end

  def test_a_cake_that_is_not_paid_asks_first
    unpaid = order("Tobias Marsh")
    3.times { advance(unpaid.id) }
    wait
    tap("Hand Over, Tobias Marsh")
    wait

    assert_kind_of C::UIAlertController, @tabs.front
    assert_equal Bakery::Stage::READY, order("Tobias Marsh").stage
  end

  def test_an_order_says_so_once_it_is_canceled
    @tabs.open(order("Casper Dune").id)
    wait(0.8)
    @counter.house.order(order("Casper Dune").id).first.cancel
    wait(0.8)

    assert_nil order("Casper Dune")
    assert_includes views.grep(C::UIButton).map { |button| button.configuration&.title.to_s }, "Reinstate Order"
  end

  def test_a_new_order_is_in_the_book_once_somebody_is_done
    before = records.orders.all.size
    @tabs.new_order
    wait(0.8)
    type("Name", "Ansel Birch")

    assert_predicate sheet, :modal_in_presentation?
    assert_equal before, records.orders.all.size
    sheet.done(nil)
    wait(0.8)

    assert order("Ansel Birch")
  end

  # What brings a photo that is still in iCloud, which arrives when the test says so.
  class FromFar
    attr_reader :progress, :stops

    def initialize
      @progress = C::NSProgress.discrete_progress_with_total_unit_count(10)
      @stops = 0
    end

    def bring(&arrived) = @arrived = arrived
    def arrive(bytes, trouble = nil) = @arrived.call(bytes, trouble)
    def stop = @stops += 1
  end

  def test_nobody_is_done_with_an_order_while_its_photo_is_on_its_way
    @tabs.new_order
    wait(0.8)
    type("Name", "Ansel Birch")
    chosen = FromFar.new
    filled.bring_photo(chosen)
    wait
    done = sheet.navigation_item.right_bar_button_item

    assert_equal [false, "Waiting for the photo"], [done.enabled?, sheet.navigation_item.subtitle.to_s]
    chosen.arrive(nil, :not_a_picture)
    wait

    assert_equal [true, ""], [done.enabled?, sheet.navigation_item.subtitle.to_s]
  end

  def test_the_row_of_a_photo_shows_how_far_it_is_and_stops_it
    filling = @counter.house.draft
    draft = FilledIn.new(filling)
    row = Bakery::IOS::PhotoRow.new(filling.first, filling.last.fetch(:photo), -> {}) { |&step| step.call }
    chosen = FromFar.new
    draft.bring_photo(chosen)
    row.show(draft)
    shown = views(row.cell.content_view)

    assert_equal chosen.progress, shown.find { |view| view.is_a?(C::UIProgressView) }.observed_progress
    shown.find { |view| view.is_a?(C::UIButton) && view.accessibility_label.to_s == "Stop Getting the Photo" }.send_actions_for_control_events(C::UIControlEventPrimaryActionTriggered)

    assert_equal [1, nil], [chosen.stops, draft.part(:photo).coming]
  end

  # Somebody of the contacts whom the test makes, as the picker gives them. It asks for nobody's.
  def contact(given, *numbers)
    C::CNMutableContact.new.tap do |contact|
      contact.given_name = given
      contact.phone_numbers = numbers.map { |number| C::CNLabeledValue.labeled_value_with_label(C::CNLabelHome, value: C::CNPhoneNumber.phone_number_with_string_value(number)) }
    end
  end

  def test_somebody_of_the_contacts_goes_into_a_new_order
    @tabs.new_order
    wait(0.8)
    draft = filled
    picking = Bakery::IOS::ContactPicking.new(sheet, sheet.filling.last.fetch(:contact)) { |&step| step.call }
    picking.contact_picker(nil, did_select_contact: contact("Ansel", "555-0199"))

    assert_equal %w[Ansel 555-0199], [draft.name, draft.phone]
  end

  def test_what_was_typed_is_asked_about_before_a_contact_takes_its_place
    @tabs.new_order
    wait(0.8)
    filled.name = "Anse"
    screen = sheet
    Bakery::IOS::ContactPicking.new(screen, sheet.filling.last.fetch(:contact)) { |&step| step.call }.contact_picker(nil, did_select_contact: contact("Ansel", "555-0199"))
    wait(0.8)

    assert_kind_of C::UIAlertController, screen.presented_view_controller
    assert_equal "Replace what is there?", screen.presented_view_controller.title.to_s
  end

  # The system's screen would open the calendars of whoever has the device, so another stands in.
  def test_the_pickup_of_an_order_is_put_before_somebody_for_their_calendar
    id = records.orders.unfinished.first.id
    entry = Bakery::ViewModels::CalendarEntry.new(id, "Pickup", Time.now + 3600, Time.now + 5400, "a:pickup/1", "")
    editor = C::UIViewController.new
    asked = []
    Bakery::IOS::PickupEditing.new(@tabs, editor: ->(given) { (asked << given) && editor }).show(entry)
    wait(0.8)

    assert_equal [entry], asked
    assert_equal editor, @tabs.presented_view_controller
  end

  # The system's chooser would open the calendars too, so another stands in for it.
  def test_the_chooser_of_a_calendar_opens_with_the_way_to_make_one
    pickups = Bakery::KeepPickups.new(FakeCalendars.new, Bakery::Presenters::ElsewherePresenter.new)
    pickups.about(records)
    chooser = C::UIViewController.new
    Bakery::IOS::CalendarChoice.new(@tabs, Bakery::Around.pickup_calendar(pickups), chooser: ->(_chosen) { chooser }).show
    wait(0.8)

    assert_equal chooser, @tabs.presented_view_controller.top_view_controller
    assert_equal ["Make a Calendar for Cakery"], chooser.toolbar_items.to_a.map { |item| item.title.to_s }
  end

  def test_a_delivery_goes_on_its_shelf_in_bags
    before = records.shelves.pantry.on_shelf("Flour")
    @tabs.present(Bakery::IOS::ShelfSheet.for(*@counter.house.shelf_entry("flour")))
    wait(0.8)
    type("Bags of 50 lb", "2")
    sheet.done(nil)
    wait(0.8)

    assert_equal before + 100, records.shelves.pantry.on_shelf("Flour")
  end

  def pantry_list
    @tabs.selected_index = 2
    wait(0.8)
    @tabs.selected_view_controller.view_controller_for_column(C::UISplitViewControllerColumnPrimary).top_view_controller
  end

  # What holding a shelf offers, by its name.
  def held(pantry, name) = pantry.menu_for(Looking.at(@counter.house.pantry).shelves.find { |shelf| shelf.name == name }).children.to_a

  # The rows of a list of orders, by their place in it.
  def order_places(list) = (0...list.collection_view.number_of_items_in_section(0)).map { |row| C::NSIndexPath.index_path_for_item(row, in_section: 0) }
  def tap_order(list, at) = list.collection_view.delegate.collection_view(list.collection_view, did_select_item_at_index_path: order_places(list).fetch(at))
  def words_in(view) = views(view).grep(C::UILabel).reject(&:hidden?).map { |label| label.text.to_s }

  def test_holding_an_ingredient_offers_the_orders_that_take_it_and_each_leads_to_its_order_and_back
    pantry = pantry_list

    assert_equal ["Orders That Take It"], held(pantry, "Lemons").map { |action| action.title.to_s }
    assert_kind_of C::UIContextMenuConfiguration, pantry.table_view.delegate.table_view(pantry.table_view, context_menu_configuration_for_row_at_index_path: C::NSIndexPath.index_path_for_row(0, in_section: 0), point: C::CGPoint[0.0, 0.0])
    held(pantry, "Lemons").first.perform_with_sender(nil, target: nil)
    wait(0.8)
    list = opened

    assert_equal ["Lemons", 2], [list.title.to_s, order_places(list).size]
    pickup = Bakery::Words.day(records.orders.all.find { |one| one.customer.name == "Imogen Vale" && one.to_bake? }.pickup)

    assert(words_in(list.view).any? { |words| words.start_with?("#{pickup}, takes 6\n") }, words_in(list.view).inspect)
    tap_order(list, 0)
    wait(0.8)

    assert_kind_of Bakery::IOS::OrderScreen, list.navigation_controller.top_view_controller
    list.navigation_controller.pop_view_controller_animated(false)
    wait(0.8)

    assert_equal list, list.navigation_controller.top_view_controller
  end

  def test_an_ingredient_that_no_order_takes_says_so_among_its_orders
    rose_water = FilledIn.new(@counter.house.ingredient)
    rose_water.name = "Rose Water"
    rose_water.unit = "ml"
    rose_water.room = "500"
    rose_water.write_down
    held(pantry_list, "Rose Water").first.perform_with_sender(nil, target: nil)
    wait(0.8)

    assert_includes views(opened.view).grep(C::UIContentUnavailableView).map { |page| page.configuration.text.to_s }, "No Orders"
  end

  def test_the_sheet_of_a_shelf_leads_to_the_orders_and_back_with_what_was_typed
    @tabs.present(@tabs.shelf_sheet("lemons"))
    wait(0.8)
    fields = views.grep(C::UITextField)
    fields.first.text = "3"
    fields.first.send_actions_for_control_events(C::UIControlEventEditingChanged)
    typed = sheet
    tap_row(typed.table_view, "Orders That Take It")
    wait(1.0)
    list = sheet

    assert_equal [2, true], [order_places(list).size, list.navigation_controller.modal_in_presentation?]
    tap_order(list, 1)
    wait(1.0)

    assert_kind_of Bakery::IOS::OrderScreen, sheet
    2.times do
      sheet.navigation_controller.pop_view_controller_animated(false)
      wait(0.8)
    end

    assert_equal [typed, "3"], [sheet, views.grep(C::UITextField).first.text.to_s]
  end

  def test_whoever_may_only_look_gets_from_a_shelf_to_each_of_its_orders_and_back
    only_look
    pantry = pantry_list

    assert_equal ["Orders That Take It"], held(pantry, "Lemons").map { |action| action.title.to_s }
    pantry.open(Looking.at(@counter.house.pantry).shelves.find { |shelf| shelf.name == "Lemons" })
    wait(0.8)
    shelf = opened
    table = shelf.table_view
    row = C::NSIndexPath.index_path_for_row(1, in_section: 1)
    table.delegate.table_view(table, did_select_row_at_index_path: row)
    wait(0.8)

    assert_kind_of Bakery::IOS::OrderScreen, shelf.navigation_controller.top_view_controller
    shelf.navigation_controller.pop_view_controller_animated(false)
    wait(0.8)

    assert_equal shelf, shelf.navigation_controller.top_view_controller
  end

  # What somebody can see while they type in a field: the texts that are whole, between the title and
  # the keyboard of the sheet, or right above the keys.
  def seen_as_somebody_types(field)
    top = end_of(sheet.navigation_controller.navigation_bar)
    keys = sheet.view.convert_rect(sheet.view.keyboard_layout_guide.layout_frame, to_view: self.class.window).origin.y
    in_sheet = views(sheet.view).grep(C::UILabel).select { |label| place(label).origin.y >= top - 1 && end_of(label) <= keys + 1 }
    above = field.input_accessory_view ? views(field.input_accessory_view).grep(C::UILabel).select { |label| label.window && end_of(label) <= label.window.bounds.size.height } : []
    (in_sheet + above).reject { |label| label.hidden? || label.size_that_fits(C::CGSize[label.bounds.size.width, 100_000.0]).height > label.bounds.size.height + 1 }.map { |label| label.text.to_s }
  end

  # What stands above the keys is in the window of the keyboard, which the tests' window can't tell the
  # size of text that somebody chose.
  def size_above_keys(field, size)
    field.input_accessory_view&.trait_overrides&.preferred_content_size_category = size
    wait(0.8)
  end

  # Whether the line that somebody types in is between the title and the keyboard.
  def typing_in_sight?(field)
    keys = sheet.view.convert_rect(sheet.view.keyboard_layout_guide.layout_frame, to_view: self.class.window).origin.y
    caret = field.convert_rect(field.caret_rect_for_position(field.selected_text_range.end), to_view: self.class.window)
    caret.origin.y >= end_of(sheet.navigation_controller.navigation_bar) - 1 && caret.origin.y + caret.size.height <= keys + 1
  end

  # Somebody checks a number by what it leaves on the shelf, so that is there to read while they type it.
  def test_what_a_delivery_or_a_count_leaves_is_in_sight_while_somebody_types
    on_shelf = records.shelves.pantry.on_shelf("Flour")
    [C::UIInterfaceOrientationMaskPortrait, C::UIInterfaceOrientationMaskLandscapeRight].each do |mask|
      turn(mask)
      [C::UIContentSizeCategoryLarge, C::UIContentSizeCategoryAccessibilityExtraExtraExtraLarge].each do |size|
        text_of(size)
        @tabs.write_down("flour")
        wait(1.5)
        ingredient = records.shelves.pantry["Flour"]
        field = labeled("Loose, in lb")
        field.become_first_responder
        wait(1.0)
        size_above_keys(field, size)

        assert_includes seen_as_somebody_types(field), "On the shelf: #{Bakery::Words.amount(on_shelf, ingredient.unit)}", "as the sheet opens, #{mask} #{size}"
        field.insert_text("2")
        wait(1.0)

        assert_includes seen_as_somebody_types(field), "On the shelf: #{Bakery::Words.amount(on_shelf, ingredient.unit)} now, #{Bakery::Words.amount(on_shelf + 2, ingredient.unit)} after this", "once somebody typed, #{mask} #{size}"
        assert typing_in_sight?(field), "what they type, #{mask} #{size}"
        close
      end
    end
  ensure
    as_usual_and_upright
  end

  # The warning comes with what somebody types, and takes neither the field from them nor itself.
  def test_whoever_types_sizes_that_take_another_cake_sees_the_field_and_why
    id = order("Imogen Vale").id
    [C::UIInterfaceOrientationMaskPortrait, C::UIInterfaceOrientationMaskLandscapeRight].each do |mask|
      turn(mask)
      [C::UIContentSizeCategoryLarge, C::UIContentSizeCategoryAccessibilityExtraExtraExtraLarge].each do |size|
        text_of(size)
        @tabs.present(Bakery::IOS::DraftSheet.for(@counter.house, @counter.house.draft(id), Bakery::IOS::OrderFields))
        wait(1.0)
        sheet.table_view.scroll_to_row_at_index_path(C::NSIndexPath.index_path_for_row(1, in_section: 1), at_scroll_position: C::UITableViewScrollPositionMiddle, animated: false)
        wait(0.8)
        field = labeled("Sizes")
        field.become_first_responder
        wait(1.0)
        field.text = ""
        field.insert_text("7, 11")
        wait(1.0)
        size_above_keys(field, size)

        assert typing_in_sight?(field), "what they type, #{mask} #{size}"
        assert_includes seen_as_somebody_types(field), ANEW, "the warning, #{mask} #{size}"
        field.resign_first_responder
        wait(0.8)
        close
      end
    end
  ensure
    as_usual_and_upright
  end

  def as_usual_and_upright
    as_usual
    turn(C::UIInterfaceOrientationMaskPortrait)
  end

  def test_a_customer_is_found_and_put_right
    @tabs.selected_index = 4
    wait(0.8)
    @tabs.show_customers(Bakery::IOS::OrderActions.new(@counter, @tabs))
    wait(0.8)
    list = @tabs.selected_view_controller.view_controller_for_column(C::UISplitViewControllerColumnPrimary).top_view_controller

    assert_equal records.customers.all.size, list.table_view.number_of_rows_in_section(0)
    lucian = order("Lucian Thorn").customer.id
    list.open(lucian)
    wait(0.8)

    opened = @tabs.selected_view_controller.open_screen

    assert_equal ["Lucian Thorn", 1], [opened.title.to_s, opened.table_view.number_of_rows_in_section(1)]
    opened.actions.edit_customer(lucian)
    wait(0.8)
    type("Phone", "555-0142")
    sheet.done(nil)
    wait(0.8)

    assert_equal "555-0142", order("Lucian Thorn").customer.phone
  end

  def test_a_showpiece_is_added_changed_and_taken_away
    before = records.showpieces.all.size
    @tabs.selected_index = 3
    wait
    @tabs.edit_showpiece
    wait(0.8)

    refute sheet.navigation_item.right_bar_button_item.enabled?
    type("Name, such as Garden Party", "Aardvark")
    sheet.done(nil)
    wait(0.8)
    cakes = @tabs.selected_view_controller.top_view_controller

    assert_equal [before + 1, before + 1], [records.showpieces.all.size, cakes.collection_view.number_of_items_in_section(0)]
    first = Looking.at(@counter.house.showpieces).cakes.first

    assert_equal "Aardvark", first.name
    cakes.show(0)
    wait(0.8)
    cakes.edit(first)
    wait(1.6)

    assert_equal "Edit Showpiece", sheet.title.to_s
    close
    cakes.drop(first)
    wait

    assert_equal before, records.showpieces.all.size
  end

  # A sharing that stands as everything shared, and hears from iCloud when a test says so.
  class Shared
    def standing = Bakery::Sharing::Standing.new(kind: :shared, waiting: 0, stuck: 0, orders: 0)
    def watch = nil
    def shared? = true
    def guest? = false
    def look_again(at_once: false, &done) = @done = done
    def arrive = @done.call
  end

  # A cake takes as long to draw as the rest of its row to fill.
  def test_whoever_ends_a_search_has_the_rows_from_before_without_a_cake_drawn_again
    @tabs.selected_index = 4
    wait
    search = @tabs.selected_view_controller.view_controller_for_column(C::UISplitViewControllerColumnPrimary).top_view_controller
    search.look_for("Imogen")
    wait
    drawing = Bakery::IOS::CakeView.method(:image)
    drawn = 0
    Bakery::IOS::CakeView.define_singleton_method(:image) { |*cake| (drawn += 1) && drawing.call(*cake) }
    search.look_for("")
    wait

    assert_equal [0, true], [drawn, search.collection_view.visible_cells.count > 2]
  ensure
    Bakery::IOS::CakeView.define_singleton_method(:image, drawing) if drawing
  end

  def test_a_list_of_orders_that_is_pulled_down_stops_once_what_is_new_is_here
    sharing = Shared.new
    show(BakeryParts.share(records, sharing))
    wait
    list = @tabs.selected_view_controller.view_controller_for_column(C::UISplitViewControllerColumnPrimary).top_view_controller.collection_view
    pull = list.refresh_control
    pull.begin_refreshing
    pull.send_actions_for_control_events(C::UIControlEventValueChanged)
    wait

    assert_predicate pull, :refreshing?
    sharing.arrive
    wait

    refute_predicate pull, :refreshing?
  end

  # The scroll view of a tab's list that can be pulled down, or nil.
  def pullable_in(tab)
    @tabs.selected_index = tab
    wait
    shown = @tabs.selected_view_controller.view_controller_for_column(C::UISplitViewControllerColumnPrimary).top_view_controller
    views(shown.view).grep(C::UIScrollView).find(&:refresh_control)
  end

  def test_every_list_of_orders_can_be_pulled_down_where_the_app_can_share
    show(BakeryParts.share(records, Shared.new))
    wait

    assert(pullable_in(0), "Today")
    assert(pullable_in(1), "Calendar")
    assert(pullable_in(4), "Search")
    @tabs.selected_index = 0
    wait
    customer = Bakery::IOS::CustomerScreen.for(@counter, Bakery::IOS::OrderActions.new(@counter, @tabs), order("Imogen Vale").customer.id)
    @tabs.selected_view_controller.view_controller_for_column(C::UISplitViewControllerColumnPrimary).push_view_controller(customer, animated: false)
    wait

    assert(customer.table_view.refresh_control, "a customer's orders")
  end

  def test_no_list_is_pulled_down_where_the_app_cannot_share
    wait

    assert_equal [nil, nil, nil], [pullable_in(0), pullable_in(1), pullable_in(4)]
  end

  def test_the_calendar_can_be_pulled_down_on_an_iphone_held_sideways
    held_sideways
    show(BakeryParts.share(records, Shared.new))
    wait

    assert_kind_of C::UICollectionView, pullable_in(1)
  end

  # iCloud doesn't have to answer.
  def test_a_list_that_nothing_came_to_says_why_once_the_time_is_up
    show(BakeryParts.share(records, Shared.new))
    wait
    pull = pullable_in(0).refresh_control
    pull.begin_refreshing
    pull.send_actions_for_control_events(C::UIControlEventValueChanged)
    wait(Bakery::ShareBakery::LONGEST_LOOK + 1.5)

    refute_predicate pull, :refreshing?
    assert_equal "iCloud Can’t Be Reached", @tabs.front.title.to_s
  end

  def test_whoever_cannot_pull_asks_by_a_key
    sharing = Shared.new
    show(BakeryParts.share(records, sharing))
    wait

    assert_equal ["Look for Changes"], @tabs.key_commands.to_a.map { |key| key.title.to_s }
    @tabs.look_for_changes(nil)
    sharing.arrive
    wait

    assert_nil @tabs.presented_view_controller
  end

  def test_the_piping_is_chosen_beside_the_cake_and_its_price
    @tabs.new_order
    wait(0.8)
    sheet.table_view.scroll_to_row_at_index_path(C::NSIndexPath.index_path_for_row(3, in_section: 2), at_scroll_position: C::UITableViewScrollPositionBottom, animated: false)
    wait
    slider = labeled("Piping")
    slider.value = 4
    slider.send_actions_for_control_events(C::UIControlEventValueChanged)
    wait

    assert_equal [4, 4.0, "4 of 5"], [sheet.draft.piping, labeled("Piping, One Step").value, slider.accessibility_value.to_s]
    assert(views(slider.superview.superview).grep(Bakery::IOS::CakeView).any? { |picture| picture.cake.piping == 4 })
    slider.accessibility_increment
    wait

    assert_equal 5, sheet.draft.piping, "VoiceOver takes it a step on"
  end

  def test_a_showpiece_on_the_whole_screen_stands_on_the_counter_with_its_name_on_glass
    @tabs.selected_index = 3
    wait
    cakes = @tabs.selected_view_controller.top_view_controller
    cakes.show(0)
    wait(0.8)
    showpiece = Looking.at(@counter.house.showpieces).cakes.first
    glass = views.grep(C::UIVisualEffectView).find { |view| views(view).grep(C::UILabel).any? { |label| label.text.to_s == showpiece.name } }

    assert_equal [showpiece.name, showpiece.size], views(glass).grep(C::UILabel).map { |label| label.text.to_s }.first(2)
    picture = views.grep(Bakery::IOS::CakeOnCounter).first

    assert_operator place(picture).origin.y + picture.base, :<=, place(glass).origin.y, "nothing of the cake is under the glass"
    held_sideways
    wait(0.8)

    assert_operator place(picture).origin.x + picture.bounds.size.width - picture.side, :<=, place(glass).origin.x, "nor beside it, held sideways"
  end

  def test_an_order_that_somebody_undid_is_no_longer_open
    @tabs.selected_index = 0
    id = FilledIn.new(@counter.house.draft(customer: order("Lucian Thorn").customer.id)).write_down
    @tabs.open(id)
    wait(0.8)

    assert_kind_of Bakery::IOS::OrderScreen, @tabs.selected_view_controller.open_screen
    @counter.history.manager.undo
    wait(1.0)

    refute_kind_of Bakery::IOS::OrderScreen, @tabs.selected_view_controller.open_screen
  end

  def test_a_shelf_opens_beside_the_pantry_or_as_a_sheet
    @tabs.selected_index = 2
    wait(0.8)
    beside = @tabs.selected_view_controller
    pantry = beside.view_controller_for_column(C::UISplitViewControllerColumnPrimary).top_view_controller
    pantry.open(Looking.at(@counter.house.pantry).shelves.first)
    wait(0.8)

    assert_kind_of beside.collapsed? ? Bakery::IOS::ShelfSheet : Bakery::IOS::ShelfScreen, beside.collapsed? ? sheet : beside.open_screen
  end

  # The bakery is somebody else's from now on, who lets this person only look.
  def only_look
    @folder.book.may_change = false
    records.read_again
    wait
  end

  def bar(screen) = screen.navigation_item.right_bar_button_items.to_a.select(&:enabled?).map { |button| button.accessibility_label || button.title }.map(&:to_s)
  def opened = @tabs.selected_view_controller.open_screen
  def rows(page) = page.sections.call.values.flatten

  # Each screen is as it was, and what would change something is off or gone.
  def test_whoever_may_only_look_finds_nothing_that_would_change_the_bakery
    before = records.changes.count
    only_look
    actions = Bakery::IOS::OrderActions.new(@counter, @tabs)
    5.times do |at|
      @tabs.selected_index = at
      wait

      refute_includes views.grep(C::UIButton).select(&:enabled?).map { |button| button.accessibility_label.to_s }, "New Order"
    end
    id = order("Imogen Vale").id

    assert_equal [nil, nil], [actions.swipe(id, nil), actions.swipe_on(id, nil)]
    # Until the pickup, their own calendar is there.
    assert_empty actions.menu(id, nil).children.to_a.map { |one| one.title.to_s } - ["Add to Calendar"]
    @tabs.selected_index = 0
    wait

    assert_match(/only to look at\z/, @tabs.selected_view_controller.view_controller_for_column(C::UISplitViewControllerColumnPrimary).top_view_controller.navigation_item.subtitle.to_s)
    @tabs.open(order("Tobias Marsh").id)
    wait(0.8)

    refute_includes bar(opened), "Edit"
    assert_equal [], views(opened.view).select { |view| (view.is_a?(C::UISwitch) || view.is_a?(C::UIButton)) && view.enabled? }.map { |view| view.accessibility_label.to_s } - ["Back"]
    @tabs.selected_index = 2
    wait(0.8)
    pantry = @tabs.selected_view_controller.view_controller_for_column(C::UISplitViewControllerColumnPrimary).top_view_controller
    pantry.open(Looking.at(@counter.house.pantry).shelves.first)
    wait(0.8)

    assert_kind_of Bakery::IOS::ShelfScreen, opened
    assert_empty views(opened.view).grep(C::UIButton).select { |button| button.enabled? && button.configuration&.title.to_s == "Came In, Counted, or Lost" }
    assert_equal before, records.changes.count
  end

  def test_the_settings_say_why_somebody_who_may_only_look_can_not_change_them
    only_look
    @tabs.show_settings
    wait(0.8)
    first = sheet

    assert_equal @counter.at_work.why_not, rows(first).first.cell.content_configuration.text
    assert_empty views(first.view).select { |view| [C::UITextField, C::UIStepper, C::UISwitch].any? { |kind| view.is_a?(kind) } && view.enabled? }
    rows(first).grep(Bakery::IOS::Link).find { |row| row.cell.content_configuration.text == "Flavors" }.follow
    wait(1.2)

    refute_includes rows(sheet).map { |row| row.cell.content_configuration&.text.to_s }, "Add a Flavor"
    rows(sheet).grep(Bakery::IOS::Link).first.follow
    wait(1.2)

    assert_empty views(sheet.view).select { |view| (view.is_a?(C::UITextField) || view.is_a?(C::UISwitch)) && view.enabled? }
  end

  # An iCloud that takes a moment, as one over a network does. A page that says what the app waits for is
  # on the screen by then, and UIKit complains of one that goes while it is still on its way there.
  module TakesAMoment
    def self.then(&) = C::NSTimer.scheduled_timer_with_time_interval(0.2, repeats: false) { |_timer| yield }
  end

  # The iCloud of a device, and what lets somebody into the bakeries of others, that take one.
  class FarCloud < FakeCloud::OfAnApp
    def look(names, &found) = TakesAMoment.then { super(names, &found) }
  end

  class FarInvitations < FakeCloud::Invitations
    def accept(invitation, &answer) = TakesAMoment.then { super(invitation, &answer) }
  end

  # Wren, who is invited to the bakery of Ada, and has one on this device too, unless it has yet to be
  # `begun`.
  def wren(begun: true)
    cloud = FakeCloud.new
    ada = SharingDevice.new(cloud, File.join(@place, "Ada")).begin
    ada.take_order("Ansel Birch")
    ada.run
    bakeries = Bakery::Bakeries.new(File.join(@place, "Wren")) { |membership| FarCloud.new(cloud, "wren", host: membership&.owner) }
    if begun
      mine = bakeries.keeper
      BakeryParts.beginning(mine.records).call
      mine.close
    end
    invitations = FarInvitations.new(cloud, "wren")
    bakery = Bakery::OpenBakery.new(bakeries.keeper, sample: ->(_) {}, bakeries:, invitations:)
    screens = Bakery::IOS::Opening.new(self.class.window, Bakery::Opening.new(bakery, presenters: Bakery::Presenters::Phone.new), invitations:) do |counter|
      @counter = counter
      @tabs = counter.tabs
    end
    screens.open
    wait
    yield screens, cloud, FakeCloud::Invitations::Invitation.new("ada", "Ada’s Bakery", :change), invitations, bakery
  ensure
    close
    ada&.folder&.close
    bakery&.keeper&.close
  end

  # What somebody fills in in the sheet that is open.
  def filled = FilledIn.new(sheet.filling)
  # Moves an order on, where nothing has to be asked.
  def advance(id) = @counter.house.moving_on(id).first.advance
  def names = Looking.at(@counter.house.book("All Orders")).lines.map(&:customer)
  def texts(page) = rows(page).map { |row| row.cell.content_configuration&.text.to_s }

  def test_whoever_opens_an_invitation_goes_to_that_bakery_and_back_to_theirs
    wren do |screens, _cloud, invitation, _invitations, _bakery|
      screens.accept(invitation)
      wait(1.0)

      assert_equal [["Ansel Birch"], "What Should the Others Call You?"], [names, @tabs.front.title.to_s]
      close
      @tabs.show_settings
      wait(0.8)

      assert_equal ["Bakery", "Ada’s Bakery"], texts(sheet).first(2)
      refute_includes texts(sheet), "Make a Copy"
      rows(sheet).find { |row| row.cell.content_configuration&.text.to_s == "People in the Bakery" }.follow
      wait(1.2)

      assert_equal ["You", "Somebody without a name yet"], texts(sheet).first(2)
      assert_includes texts(sheet), "Leave Bakery"
      close
      screens.go_to(nil)
      wait

      assert_empty names
    end
  end

  def test_whoever_is_taken_out_is_told_and_finds_their_bakery
    wren do |screens, cloud, invitation, _invitations, _bakery|
      screens.accept(invitation)
      wait(1.0)
      close
      cloud.let_in("ada", "wren", nil)
      @counter.share.first.look_again(at_once: true)
      wait(1.0)

      assert_equal ["You’re No Longer in “Ada’s Bakery”", []], [@tabs.front.title.to_s, names]
    end
  end

  # The page that asks how to begin a bakery comes after others, which an alert would go with.
  def test_whoever_is_taken_out_and_has_no_bakery_is_told_too
    wren(begun: false) do |screens, cloud, invitation, _invitations, _bakery|
      screens.accept(invitation)
      wait(1.0)
      close
      cloud.let_in("ada", "wren", nil)
      @counter.share.first.look_again(at_once: true)
      wait(1.5)
      page = self.class.window.root_view_controller

      assert_equal ["Welcome to Your Bakery", "You’re No Longer in “Ada’s Bakery”"], [said_on(page).text, page.presented_view_controller&.title].map(&:to_s)
      page.dismiss_view_controller_animated(false, completion: nil)
      wait
    end
  end

  def test_an_invitation_that_is_no_good_says_why
    wren do |screens, _cloud, invitation, invitations, _bakery|
      invitations.why = :gone
      screens.accept(invitation)
      wait(1.0)

      assert_equal ["You Aren’t in the Bakery", []], [@tabs.front.title.to_s, names]
    end
  end

  # The screens whose bars have the Collaboration button: the list of Today, and on an iPad, what is beside it.
  def bars_of_today
    beside = @tabs.tabs.first_object.view_controller
    [beside.view_controller_for_column(C::UISplitViewControllerColumnPrimary).view_controllers.first_object, *(beside.open_screen unless beside.collapsed?)]
  end

  def buttons_in(screen) = screen.navigation_item.left_bar_button_items.to_a.select { |item| item.title.to_s == "People in the Bakery" }

  # The one that shows, or nil.
  def together = bars_of_today.flat_map { |screen| buttons_in(screen) }.find { |item| !item.hidden? }

  def press_together
    views(together.custom_view).find { |view| view.is_a?(C::UIButton) }.send_actions_for_control_events(C::UIControlEventTouchUpInside)
    wait(1.0)
  end

  def news = (@counter.share.first.look_again(at_once: true)) || wait(1.0)

  def test_today_shows_that_others_are_in_the_bakery_for_as_long_as_somebody_is
    wren do |_screens, cloud, _invitation, invitations, _bakery|
      assert_nil together
      OrderParts.take(@counter.house.instance_variable_get(:@records), history: @counter.history).call(customer: Bakery::Customer.new(name: "Lucian Marsh"), allergy_free: true)
      wait(1.0)
      cloud.let_in("wren", "ada", :look)
      news

      assert_equal [[nil], "People in the Bakery, 2"], [invitations.places.uniq, together.custom_view.accessibility_label.to_s]
      assert_predicate together.custom_view, :accessibility_element?
      # Without a share, it leads to the page.
      press_together

      assert_equal ["People in the Bakery", ["You", "Somebody without a name yet"]], [sheet.title.to_s, texts(sheet).first(2)]
      close
      cloud.let_in("wren", "ada", nil)
      news

      assert_nil together
    end
  end

  # An iPad has it over the order that is open, and in a narrow window, over the list.
  def test_the_button_is_in_the_bar_that_has_room_for_it
    wren do |screens, _cloud, invitation, _invitations, _bakery|
      screens.accept(invitation)
      wait(1.0)
      close
      where = -> { bars_of_today.map { |screen| buttons_in(screen).count { |item| !item.hidden? } } }
      beside = @tabs.tabs.first_object.view_controller

      assert_equal(beside.collapsed? ? [1] : [0, 1], where.call)
      next if beside.collapsed?

      @tabs.open(Looking.at(@counter.house.book("All Orders")).lines.first.id)
      wait(1.0)

      assert_kind_of Bakery::IOS::OrderScreen, beside.open_screen
      assert_equal [0, 1], where.call
      self.class.window.trait_overrides.horizontal_size_class = C::UIUserInterfaceSizeClassCompact
      wait(1.5)

      assert_equal [true, []], [beside.collapsed?, buttons_in(beside.open_screen)]
      # The order covers the list until somebody goes back to it.
      beside.view_controller_for_column(C::UISplitViewControllerColumnPrimary).pop_to_root_view_controller_animated(false)
      wait(1.5)

      assert_equal [1], where.call
      self.class.window.trait_overrides.remove_trait(C::UITraitHorizontalSizeClass)
      wait(1.5)

      assert_equal [false, [0, 1]], [beside.collapsed?, where.call]
    end
  end

  # The system's popover, by what stands for a share.
  def test_the_popover_says_who_is_there_and_stays_while_others_come
    wren do |screens, cloud, invitation, invitations, _bakery|
      invitations.provider = C::NSItemProvider.alloc.init_with_object("what stands for a share")
      screens.accept(invitation)
      wait(1.0)
      close
      press_together
      said = -> { views.grep(C::UILabel).map { |label| label.text.to_s } & ["You", "Can change the bakery", "Can only look", "Somebody without a name yet", "Owner"] }

      assert_equal ["You", "Can change the bakery", "Somebody without a name yet", "Owner"], said.call
      cloud.let_in("ada", "wren", :look)
      news

      assert_equal ["You", "Can only look", "Somebody without a name yet", "Owner"], said.call
      views.grep(C::UIButton).find { |button| button.configuration&.title.to_s == "People in the Bakery…" }.send_actions_for_control_events(C::UIControlEventPrimaryActionTriggered)
      wait(1.5)

      assert_equal "People in the Bakery", sheet.title.to_s
      assert_includes texts(sheet), "Leave Bakery"
    end
  end

  def test_an_app_that_can_not_share_has_no_button_for_who_is_in_the_bakery = assert_nil(together)

  # Stands as a test says.
  class FakeSharing
    attr_reader :told

    def initialize(kind) = (@kind = kind) && @told = []
    def standing = Bakery::Sharing::Standing.new(kind: @kind, waiting: 2, stuck: 0, orders: 0, to_come: @kind == :arriving)
    def watch = nil
    def shared? = true
    def go_ahead = told << :go_ahead
    def look_again(at_once:, &done) = told << at_once << done
  end

  # Stands for an iCloud that can't say whether the bakery is shared.
  class OutOfReach
    def share(_title) = yield(nil, :later)
    def why(error) = (:too_many if error)
  end

  # iOS's sheet calls the block once it has closed, however the invitation ended.
  def test_the_sheet_of_the_first_invitation_says_how_it_ended
    show(share = BakeryParts.share(records, sharing = FakeSharing.new(:shared)))
    people = Bakery::Around.people(BakeryParts.work_together(records, share, nil), Bakery::Presenters::Phone.new)
    inviting = Bakery::IOS::Inviting.new(OutOfReach.new, people, sharing)
    inviting.open(@tabs, nil)
    wait(0.8)

    assert_equal "Nobody Was Invited", @tabs.front.title.to_s
    close
    sheet = inviting.hear(C::UIActivityViewController.alloc.init_with_activity_items(["pears"], application_activities: nil))
    canceled = C::NSError.error_with_domain(C::NSCocoaErrorDomain, code: C::NSUserCancelledError, user_info: nil)
    [nil, canceled].each { |error| sheet.completion_with_items_handler.call(nil, false, nil, error) }
    wait

    assert_equal [[true, nil] * 2, nil], [sharing.told, @tabs.presented_view_controller]
    sheet.completion_with_items_handler.call(nil, false, nil, C::NSError.error_with_domain("CKErrorDomain", code: 29, user_info: nil))
    wait(0.8)

    assert_equal "Nobody Was Invited", @tabs.front.title.to_s
  end

  # iOS lets the app run for a while, unseen, until it hears that the app is done.
  def test_a_notification_has_the_app_look_for_what_is_new_and_say_when_it_is_done
    application = C::UIApplication.shared_application
    told = []
    tell = -> { application.delegate.application(application, did_receive_remote_notification: {}, fetch_completion_handler: ->(result) { told << result }) }
    tell.call

    assert_equal [C::UIBackgroundFetchResultNoData], told
    show(BakeryParts.share(records, sharing = FakeSharing.new(:shared)))
    self.class.window.window_scene.delegate.counter = @counter
    tell.call

    assert_equal [true, 1], [sharing.told.first, told.size]
    sharing.told.last.call

    assert_equal [C::UIBackgroundFetchResultNoData, C::UIBackgroundFetchResultNewData], told
  ensure
    self.class.window.window_scene.delegate.counter = nil
  end

  def test_the_settings_say_how_the_sharing_stands_and_ask_before_a_choice
    show(BakeryParts.share(records, FakeSharing.new(:removed)))
    wait
    @tabs.show_settings
    wait(0.8)
    row = sheet.sections.call.fetch("iCloud").first
    row.show(nil)

    assert_equal "Your Bakery Was Deleted from iCloud", row.cell.content_configuration.text
    row.follow
    wait(0.8)

    assert_kind_of C::UIAlertController, @tabs.front
  end

  def test_the_first_start_asks_how_to_begin
    keeper = Bakery::Keeper.new(File.join(@place, "Another"))
    opening = Bakery::Opening.new(Bakery::OpenBakery.new(keeper, sample: Bakery::Sample.method(:visit)), presenters: Bakery::Presenters::Phone.new)
    Bakery::IOS::Opening.new(self.class.window, opening) { flunk "nobody chose yet" }.open
    wait
    page = said_on(self.class.window.root_view_controller)

    assert_equal ["Welcome to Your Bakery", "Look Around", "Begin Empty"], [page.text, page.button.title, page.secondary_button.title].map(&:to_s)
  ensure
    self.class.window.root_view_controller = @tabs
    keeper&.close
  end

  # As after somebody brought back a copy. The screens of the bakery before had all of its orders.
  def test_the_screens_of_a_bakery_go_once_another_has_its_place
    old = in_steps { [0, 1, 2, 4].each { |tab| (@tabs.selected_index = tab) && wait } && @tabs.open(order("Lucian Thorn").id) || [@tabs, @tabs.selected_view_controller].map { |one| C::WeakRef.new(one) } }
    wait(0.8)
    in_steps do
      before = @tabs
      show(BakeryParts.share(@folder.records, nil))
      before.let_go
    end
    6.times { wait && GC.start }

    assert_equal([false] * old.size, old.map(&:weakref_alive?))
  end

  # Does something in a sheet for a new order, once that is there.
  def in_a_new_order
    @tabs.new_order
    wait(0.8)
    yield
  end

  # What somebody opens and closes all day.
  def opened_all_day
    {
      "a new order" => -> { @tabs.new_order },
      "a new order that somebody fills in" => -> { in_a_new_order { (filled.tiers = 3) && sheet.show } },
      "an order to change" => -> { @tabs.present(Bakery::IOS::DraftSheet.for(@counter.house, @counter.house.draft(order("Imogen Vale").id), Bakery::IOS::OrderFields)) },
      "a customer to change" => -> { Bakery::IOS::OrderActions.new(@counter, @tabs).edit_customer(order("Imogen Vale").customer.id) },
      "a showpiece" => -> { @tabs.edit_showpiece },
      "a delivery" => -> { @tabs.write_down("flour") },
      "a delivery, and from there the orders" => lambda do
        @tabs.write_down("flour")
        wait(0.8)
        tap_row(sheet.table_view, "Orders That Take It")
      end,
      "the oven" => -> { @tabs.show_oven },
      "the settings" => -> { @tabs.show_settings }
    }
  end

  # All that is in a sheet but the steppers, which UIKit never lets go of.
  def in_sheet(view) = view.is_a?(C::UIStepper) ? [] : [view, *view.subviews.flat_map { |below| in_sheet(below) }]

  # Objective-C can have what Ruby has let go of, so a table of its weak references says what is there.
  def test_each_sheet_goes_once_somebody_has_closed_it
    left = opened_all_day.transform_values do |open|
      C::NSHashTable.weak_objects_hash_table.tap do |table|
        in_steps do
          open.call
          wait(0.8)
          [*sheet.navigation_controller.view_controllers.to_a, sheet.navigation_controller, *in_sheet(sheet.view)].each { |one| table.add_object(one) }
          close
        end
        wait(0.8)
      end
    end
    8.times { wait && GC.start }

    assert_empty(in_steps { left.transform_values { |table| table.all_objects.to_a.map { |one| one.class.name }.tally }.reject { |_, some| some.empty? } })
  end

  # UIKit would keep the items of the toolbar for good.
  def test_nothing_of_the_bar_under_a_large_cake_stays_once_somebody_has_closed_it
    left = C::NSHashTable.weak_objects_hash_table
    3.times do |at|
      in_steps do
        @tabs.selected_index = 3
        wait
        @tabs.selected_view_controller.top_view_controller.show(at)
        wait(0.8)
        sheet.toolbar_items.to_a.each { |item| left.add_object(item) }
        sheet.close(nil)
      end
      wait(0.8)
    end
    8.times { wait && GC.start }

    assert_equal 0, in_steps { left.all_objects.count }
  end

  # Taps the row of a table that says something.
  def tap_row(table, text)
    paths = (0...table.number_of_sections).flat_map { |section| (0...table.number_of_rows_in_section(section)).map { |row| C::NSIndexPath.index_path_for_row(row, in_section: section) } }
    path = paths.find { |one| table.data_source.table_view(table, cell_for_row_at_index_path: one).content_configuration.then { |content| content.is_a?(C::UIListContentConfiguration) && content.text.to_s == text } }
    table.delegate.table_view(table, did_select_row_at_index_path: path)
  end

  # Whoever opens one sheet after another does so before Ruby has collected any of them.
  def test_a_sheet_takes_the_steppers_that_an_earlier_one_gave_back
    open = lambda do
      in_steps do
        @tabs.show_settings
        wait(0.8)
        close
      end
      wait(0.8)
    end
    # Another page covers the first one of the settings as the sheet goes.
    covered = lambda do
      in_steps do
        @tabs.show_settings
        wait(0.8)
        tap_row(sheet.table_view, "Flavors")
        wait(0.8)
        close
      end
      wait(0.8)
    end
    GC.disable
    open.call
    before = Bakery::IOS::Steppers::MADE.size
    3.times { open.call }
    3.times { covered.call }

    assert_equal before, Bakery::IOS::Steppers::MADE.size
    @tabs.new_order
    wait(0.8)
    stepper = labeled("Tiers")
    stepper.value = 3
    stepper.send_actions_for_control_events(C::UIControlEventValueChanged)

    assert_equal [3, 1.0, true], [sheet.draft.tiers, stepper.minimum_value, stepper.enabled?]
  ensure
    GC.enable
  end

  # What somebody asks and what they use, of which nothing may stay. A block that UIKit has holds every
  # variable of the method that made it, and Ruby can't see that such a cycle goes nowhere.
  def used_all_day
    actions = Bakery::IOS::OrderActions.new(@counter, @tabs)
    id = order("Imogen Vale").id
    {
      **opened_all_day,
      "a name that others have" => -> { in_a_new_order { (filled.name = "I") && sheet.show } },
      "typing on the cake" => -> { in_a_new_order { views.grep(Bakery::IOS::CakeWriting).first.write && wait(0.8) && sheet.view.end_editing(true) } },
      "a question for an amount" => -> { actions.pay(order("Tobias Marsh").id) },
      "a question for a word" => -> { Bakery::IOS::Kit.ask_words(@tabs, "New Flavor", "") { nil } },
      "a question before a cancellation" => -> { actions.cancel(id, @tabs.view) },
      "a menu and a swipe" => -> { [actions.menu(id, nil), actions.swipe(id, nil), actions.swipe_on(id, nil)] },
      "an order in its tab" => -> { @tabs.open(id) },
      "a customer in their tab" => -> { @tabs.show_customer(order("Lucian Thorn").customer.id) }
    }
  end

  KINDS = [C::UIControl, C::UIBarButtonItem, C::UIAction, C::UIContextualAction, C::UIViewController].freeze

  # How many of each there are more than `before`, once Ruby has collected. The last of them can take
  # some more collections than the others.
  def more_than(before)
    more = {}
    12.times do
      wait(0.2) && GC.start
      more = KINDS.to_h { |kind| [kind.name, ObjectSpace.each_object(kind).count - before.fetch(kind.name, 0)] }.select { |_, count| count >= 4 }
      break if more.empty?
    end
    more
  end

  def test_nothing_piles_up_of_what_somebody_uses_all_day
    use = lambda do |open|
      in_steps do
        open.call
        wait(0.8)
        close
      end
      wait
    end
    piled = used_all_day.filter_map do |name, open|
      2.times { use.call(open) }
      before = more_than({})
      4.times { use.call(open) }
      more = more_than(before)
      [name, more] if more.any?
    end

    assert_empty piled
  end

  def test_what_stands_beside_a_list_goes_once_something_else_does
    left = in_steps do
      { 0 => Bakery::IOS::OrderScreen.for(@counter, Bakery::IOS::OrderActions.new(@counter, @tabs), order("Imogen Vale").id),
        2 => Bakery::IOS::ShelfScreen.for(@counter, "flour"),
        4 => Bakery::IOS::CustomerScreen.for(@counter, Bakery::IOS::OrderActions.new(@counter, @tabs), order("Imogen Vale").customer.id) }.map do |tab, screen|
        @tabs.selected_index = tab
        wait
        @tabs.selected_view_controller.open(screen)
        wait(0.8)
        @tabs.selected_view_controller.close
        wait(0.8)
        [screen.class.name, C::WeakRef.new(screen)]
      end
    end
    8.times { wait && GC.start }

    assert_empty left.select { |_, one| one.weakref_alive? }.map(&:first)
  end

  # The list of each tab, and what stands beside it.
  def screens_of(tabs)
    tabs.child_view_controllers.to_a.flat_map do |one|
      next one.top_view_controller unless one.is_a?(Bakery::IOS::Beside)

      [one.nothing, one.view_controller_for_column(C::UISplitViewControllerColumnPrimary).top_view_controller]
    end
  end

  # UIKit has each tab for as long as the app runs, and a tab has what it showed. A screen that is left
  # there without its Ruby object gets a message as soon as UIKit loads its view, however much later.
  def test_the_screens_that_nobody_has_been_to_go_too
    left = C::NSHashTable.weak_objects_hash_table
    in_steps do
      wren do |screens, _cloud, invitation, _invitations, _bakery|
        in_steps { screens_of(@tabs).each { |screen| left.add_object(screen) } }

        assert_equal 9, left.all_objects.count
        screens.accept(invitation)
        wait(1.0)
      end
    end
    6.times { wait && GC.start }

    assert_equal 0, left.all_objects.count
  end

  # An owner whose bakery is in a folder, as the app has it, with the sample in it.
  def an_owner(help: nil, **)
    keeper = Bakery::Keeper.new(File.join(@place, "Owner"))
    Bakery::Sample.visit(keeper.records)
    bakery = Bakery::Opening.new(Bakery::OpenBakery.new(keeper, sample: nil, **), presenters: Bakery::Presenters::Phone.new)
    screens = Bakery::IOS::Opening.new(self.class.window, bakery, help:) do |counter|
      @counter = counter
      @tabs = counter.tabs
    end
    screens.open
    wait(0.8)
    yield screens, bakery, keeper
  ensure
    help&.let_go
    close
    keeper&.close
  end

  def follow(title)
    (rows(sheet).find { |row| row.cell.content_configuration&.text.to_s == title } || flunk("no row says #{title}")).follow
    wait(0.8)
  end

  # A table has cells only for what shows, and what somebody does with a copy is at the end of the settings.
  def scroll_to_the_end
    table = sheet.table_view
    last = table.number_of_sections - 1
    end_of_it = C::NSIndexPath.index_path_for_row(table.number_of_rows_in_section(last) - 1, in_section: last)
    # The first time, the table only guesses how high the rows are that nobody has seen.
    2.times do
      table.scroll_to_row_at_index_path(end_of_it, at_scroll_position: C::UITableViewScrollPositionBottom, animated: false)
      wait
    end
  end

  # What locks a copy for as long as a test says, as years of photos take.
  Locking = Struct.new(:done, :more, :stopped) do
    def go_on = more && !stopped
    def stop = self.stopped = true
    def result = nil
  end

  # Has the owner's bakery lock its next copy so.
  def locking(keeper)
    work = Locking.new(0.25, true)
    keeper.define_singleton_method(:lock_copy) { |path, _password| FileUtils.mkdir_p(File.dirname(path)) && File.write(path, "a copy") && work }
    work
  end

  # Waits for as long as a slow device may take.
  def wait_until
    300.times { yield ? break : wait(0.1) }
  end

  def said = views.grep(C::UILabel).map { |label| label.text.to_s }

  def test_somebody_locks_a_copy_and_goes_elsewhere_until_it_is_ready
    an_owner do |screens, _bakery, keeper|
      work = locking(keeper)
      @tabs.show_settings
      wait(0.8)
      follow("Make a Copy with a Password")
      type("Password", "tart")
      type("The same again", "tarts")
      wait

      assert(said.any? { |words| words.include?("easy to guess") } && said.any? { |words| words.include?("aren’t the same") })
      assert labeled("Password").is_secure_text_entry
      type("The same again", "tart")
      follow("Lock the Copy")

      scroll_to_the_end

      assert_in_delta 0.25, views.grep(C::UIProgressView).first.progress
      assert labeled("Stop Locking the Copy")
      close
      @tabs.selected_index = 1
      wait

      assert_same @tabs, @tabs.front
      work.more = false
      wait_until { @tabs.front.is_a?(C::UIDocumentPickerViewController) }

      assert_kind_of C::UIDocumentPickerViewController, @tabs.front
      # Whoever leaves it can choose a place later.
      screens.copies.document_picker_was_cancelled(nil)
      close
      @tabs.show_settings
      wait(0.8)

      assert_includes texts(sheet), "Save the Copy with a Password…"
      close
      screens.copies.save
      wait
      screens.copies.document_picker(nil, did_pick_documents_at_ur_ls: C::NSArray.array)

      refute_predicate screens.copies, :ready?
    end
  end

  # Somebody who leaves the picker gives up a copy that anybody could read.
  def test_a_copy_without_a_password_is_made_the_same_way_and_never_stays
    an_owner do |screens, _bakery, keeper|
      work = Locking.new(0.25, true)
      made = nil
      keeper.define_singleton_method(:copy_to) { |path| FileUtils.mkdir_p(made = path) && work }
      @tabs.show_settings
      wait(0.8)
      follow("Make a Copy")
      scroll_to_the_end

      assert_in_delta 0.25, views.grep(C::UIProgressView).first.progress
      assert labeled("Stop Copying the Bakery")
      refute_includes texts(sheet), "Make a Copy"
      work.more = false
      wait_until { @tabs.front.is_a?(C::UIDocumentPickerViewController) }

      assert_path_exists made
      screens.copies.document_picker_was_cancelled(nil)

      refute_path_exists made
      refute_predicate screens.copies, :ready?
    end
  end

  def test_a_copy_that_somebody_stops_locking_is_gone
    an_owner do |screens, _bakery, keeper|
      work = locking(keeper)
      controller, _shown, lock = screens.new_password
      controller.first("tart")
      controller.again("tart")
      screens.lock(lock)
      @tabs.show_settings
      wait(0.8)
      scroll_to_the_end
      tap("Stop Locking the Copy")
      wait

      assert work.stopped
      assert_nil screens.copies.progress
      refute_predicate screens.copies, :ready?
      assert_includes texts(sheet), "Make a Copy with a Password"
    end
  end

  # Gives each password in the place of whoever types one, and has what the app asked.
  def typing(*passwords)
    asked = []
    kit = Bakery::IOS::Kit.singleton_class
    kit.alias_method(:asks_for_real, :ask_password)
    kit.define_method(:ask_password) { |_screen, _title, text, _go_on, &typed| (asked << text) && typed.call(passwords.shift) }
    yield asked
  ensure
    kit.alias_method(:ask_password, :asks_for_real)
  end

  def locked_copy(bakery)
    path = File.join(@place, "Copy.age")
    controller, _shown, lock = bakery.new_password
    controller.first("tart")
    controller.again("tart")
    copy = CopySeen.new(lock.call(path))
    nil while copy.go_on
    C::NSURL.file_url_with_path(path)
  end

  def test_a_locked_copy_comes_back_once_the_password_is_right
    an_owner do |screens, bakery, keeper|
      copy = locked_copy(bakery)
      before = keeper.records.orders.all.size
      OrderParts.take(keeper.records, history: @counter.history).call(allergy_free: true)
      typing("tarts", "tart") do |asked|
        screens.bring_back(copy)
        wait_until { asked.size == 2 && @tabs.front == @tabs && keeper.records.orders.all.size == before }

        assert_equal ["Enter the password that it was locked with.", "The password is wrong, or the file is damaged."], asked
        assert_equal before, Looking.at(@counter.house.book("All Orders")).lines.size
      end
    end
  end

  def test_a_copy_without_a_password_comes_back_and_one_that_is_none_changes_nothing
    an_owner do |screens, _bakery, keeper|
      path = File.join(@place, "Copy")
      keeper.copy_to(path).then { |work| nil while work.go_on }
      before = keeper.records.orders.all.size
      OrderParts.take(keeper.records, history: @counter.history).call(allergy_free: true)
      tabs = @tabs
      nothing = File.join(@place, "Nothing").tap { |folder| FileUtils.mkdir_p(folder) }
      screens.bring_back(C::NSURL.file_url_with_path(nothing))
      wait_until { @tabs.front.is_a?(C::UIAlertController) }

      assert_equal ["The copy wasn’t brought back.", tabs], [@tabs.front.title.to_s, @tabs]
      close
      screens.bring_back(C::NSURL.file_url_with_path(path))
      wait_until { @tabs != tabs && @tabs.front == @tabs }

      assert_equal [before, before], [keeper.records.orders.all.size, Looking.at(@counter.house.book("All Orders")).lines.size]
    end
  end

  # As years of orders take. The page stays until the bakery of the copy is there.
  def test_a_page_says_how_far_a_copy_is_and_then_that_the_bakery_opens
    an_owner do |screens, bakery, keeper|
      work = Struct.new(:done, :more) { def go_on = more }.new(0.25, true)
      closing = nil
      keeper.define_singleton_method(:bring_back) { |_copy, _password, &block| (closing = block) && work }
      screens.bring_back(C::NSURL.file_url_with_path(keeper.path))
      wait_until { @tabs.front != @tabs && !@tabs.front.being_presented? }
      page = @tabs.front
      look = -> { page.view.subviews.first_object.configuration }
      wait(0.3)

      assert_equal ["Bringing Back the Copy", "25% done", "Stop"], [look.call.text, look.call.secondary_text, look.call.button.title].map(&:to_s)
      closing.call
      said = nil
      door = bakery.door.first
      real = door.method(:open)
      door.define_singleton_method(:open) { (said = [look.call.secondary_text.to_s, look.call.button.title.to_s]) && real.call }
      tabs = @tabs
      work.more = false
      wait_until { @tabs != tabs && @tabs.front == @tabs }

      assert_equal ["Opening the bakery…", ""], said
    end
  end

  def test_whoever_stops_a_copy_on_its_way_has_what_they_had
    an_owner do |screens, bakery, keeper|
      work = Locking.new(0.25, true)
      keeper.define_singleton_method(:bring_back) { |_copy, _password| work }
      copy = locked_copy(bakery)
      tabs = @tabs
      typing("tart") do
        screens.bring_back(copy)
        wait_until { @tabs.front != @tabs && !@tabs.front.being_presented? }
        page = @tabs.front

        assert_predicate page, :modal_in_presentation?
        views(page.view).grep(C::UIButton).first.send_actions_for_control_events(C::UIControlEventPrimaryActionTriggered)
        wait(1.0)

        assert work.stopped
        assert_same tabs, @tabs.front
        assert Bakery::IOS::Kit.looked(bakery.door).open
      end
    end
  end

  # What gets a copy from iCloud, as long as a test says.
  Coming = Struct.new(:more, :stopped) do
    def go_on = more
    def files = nil
    def stop = self.stopped = true
  end

  def test_a_page_says_that_a_locked_copy_comes_from_icloud_and_the_password_follows
    coming = Coming.new(true)
    an_owner(fetching: ->(_path) { coming if coming.more }) do |screens, bakery, keeper|
      copy = locked_copy(bakery)
      orders = keeper.records.orders.all.size
      tabs = @tabs
      typing("tart") do |asked|
        screens.bring_back(copy)
        wait_until { @tabs.front != @tabs && !@tabs.front.being_presented? }
        look = @tabs.front.view.subviews.first_object.configuration

        assert_equal ["Getting the Copy from iCloud", "Waiting for iCloud…", "Stop"], [look.text, look.secondary_text, look.button.title].map(&:to_s)
        assert_empty asked
        coming.more = false
        wait_until { @tabs != tabs && @tabs.front == @tabs }

        assert_equal [["Enter the password that it was locked with."], orders], [asked, keeper.records.orders.all.size]
      end
    end
  end

  # Runs the block in a fiber, whose stack goes with it, so that nothing left there keeps a screen.
  def in_steps(&) = Fiber.new(&).resume

  # The window as on a device whose owner chose the largest text, or that somebody holds sideways,
  # which leaves a screen little height.
  def largest_text = text_of(C::UIContentSizeCategoryAccessibilityExtraExtraExtraLarge)
  def text_of(size) = self.class.window.trait_overrides.preferred_content_size_category = size
  def held_sideways = self.class.window.trait_overrides.vertical_size_class = C::UIUserInterfaceSizeClassCompact

  def as_usual
    [C::UITraitPreferredContentSizeCategory, C::UITraitVerticalSizeClass].each { |trait| self.class.window.trait_overrides.remove_trait(trait) }
    wait
  end

  def place(view) = view.convert_rect(view.bounds, to_view: self.class.window)
  def end_of(view) = place(view).then { |rect| rect.origin.y + rect.size.height }

  # What a page says that has nothing else on it.
  def said_on(page) = views(page.view).grep(C::UIContentUnavailableView).first.configuration

  # Somebody who can't get at the choices can't go on.
  def test_the_choices_about_a_damaged_bakery_can_be_scrolled_to_in_the_largest_text
    largest_text
    text = "The file is damaged. Nothing has been changed. You can bring back a copy, or go on without the changes that it had. The file as it is now is set aside."
    page = Bakery::IOS::Kit.page(C::UIContentUnavailableConfiguration.empty_configuration.tap { |one| one.button = C::UIButtonConfiguration.filled_button_configuration.tap { |look| look.title = "Go On" } }, "The bakery can’t open.", text)
    self.class.window.root_view_controller = page
    wait
    said = views(page.view).grep(C::UIContentUnavailableView).first
    scroll = views(said).grep(C::UIScrollView).first
    button = views(said).grep(C::UIButton).first
    reach = button.convert_rect(button.bounds, to_view: scroll)

    assert_predicate said, :scroll_enabled?
    assert_operator reach.origin.y + reach.size.height, :<=, scroll.content_size.height
  ensure
    self.class.window.root_view_controller = @tabs
  end

  def test_what_comes_next_for_an_order_is_beside_its_cake_on_an_iphone_held_sideways
    held_sideways
    @tabs.open(order("Imogen Vale").id)
    wait(0.8)
    button = labeled("Finish Decorating")

    assert_operator end_of(button), :<, end_of(views.grep(Bakery::IOS::CakeView).first) + place(button).size.height
  end

  def test_an_order_s_sheet_says_the_whole_day_of_pickup_in_the_largest_text
    largest_text
    @tabs.new_order(pickup: Time.new(2027, 3, 6, 12))
    wait(0.8)
    sheet.table_view.scroll_to_row_at_index_path(C::NSIndexPath.index_path_for_row(0, in_section: 3), at_scroll_position: C::UITableViewScrollPositionTop, animated: false)
    wait

    assert_includes views.grep(C::UILabel).reject(&:hidden?).map { |label| label.text.to_s }, "Sat, Mar 6 at 12:00 PM"
  end

  SIZES = [C::UIContentSizeCategoryLarge, C::UIContentSizeCategoryExtraExtraExtraLarge, C::UIContentSizeCategoryAccessibilityMedium, C::UIContentSizeCategoryAccessibilityLarge, C::UIContentSizeCategoryAccessibilityExtraExtraExtraLarge].freeze

  # The words that a button in a row breaks, though the row is wide enough for each of them.
  def broken_in(table)
    table.visible_cells.to_a.flat_map do |cell|
      room = cell.content_view.layout_margins_guide.layout_frame.size.width
      views(cell.content_view).grep(C::UIButton).flat_map do |button|
        label = button.title_label
        around = button.bounds.size.width - label.bounds.size.width
        label.text.to_s.split.select do |word|
          wide = label_of(word, label.font).size_that_fits(C::CGSize[10_000.0, 10_000.0]).width
          wide > label.bounds.size.width + 1 && wide + around <= room
        end
      end
    end
  end

  def label_of(word, font)
    C::UILabel.new.tap do |label|
      label.font = font
      label.text = word
    end
  end

  # The window as narrow as somebody can make it on an iPad, which an iPhone is anyway.
  def narrow
    window = self.class.window
    before = window.frame
    window.trait_overrides.horizontal_size_class = C::UIUserInterfaceSizeClassCompact
    window.frame = C::CGRect[0.0, 0.0, [before.size.width, 400.0].min, before.size.height]
    wait
    yield
  ensure
    window.trait_overrides.remove_trait(C::UITraitHorizontalSizeClass)
    window.frame = before
    wait
  end

  def test_no_choice_in_a_sheet_breaks_within_a_word_that_its_row_has_room_for
    broken = []
    narrow do
      SIZES.product([[], ["Tree Nuts", "Crustacean Shellfish"]]) do |size, allergies|
        text_of(size)
        @tabs.new_order
        wait(0.8)
        allergies.each { |name| filled.allergies.toggle(name) }
        filled.shape = "Rectangle" if allergies.any?
        sheet.show
        [0, 1, 2].each do |section|
          sheet.table_view.scroll_to_row_at_index_path(C::NSIndexPath.index_path_for_row(0, in_section: section), at_scroll_position: C::UITableViewScrollPositionTop, animated: false)
          wait
          broken.concat(broken_in(sheet.table_view).map { |word| [size.to_s, word] })
        end
        close
      end
    end

    assert_empty broken.uniq
  end

  # What shows of a page's rows and headings: the texts, and those that have less room than they take.
  def shown_in(table)
    shown = place(table)
    labels = views(table).grep(C::UILabel).reject { |label| label.hidden? || label.text.to_s.empty? }
    labels = labels.select { |label| place(label).then { |rect| rect.origin.y >= shown.origin.y && rect.origin.y < shown.origin.y + shown.size.height } }
    cut = labels.reject { |label| label.size_that_fits(C::CGSize[label.bounds.size.width, 100_000.0]).height <= label.bounds.size.height + 1 }
    # A row that is too low hides what goes over its edge.
    cut |= table.visible_cells.to_a.flat_map { |cell| (views(cell.content_view).grep(C::UILabel) & labels).select { |label| end_of(label) > end_of(cell) + 1 } }
    [labels, cut].map { |some| some.map { |label| label.text.to_s } }
  end

  def titles_in(table) = (0...table.number_of_sections).map { |at| table.data_source.table_view(table, title_for_header_in_section: at).to_s }

  # The headings that show over the rows of another section, each with the one that belongs there.
  def wrong_headings_in(table)
    titles_in(table).each_with_index.filter_map do |title, at|
      header = table.header_view_for_section(at) or next
      said = views(header).grep(C::UILabel).map { |label| label.text.to_s }.reject(&:empty?)
      [title, said] unless said.all?(title)
    end
  end

  def scroll_to_section(table, title)
    at = titles_in(table).index(title)
    2.times do
      table.scroll_to_row_at_index_path(C::NSIndexPath.index_path_for_row(0, in_section: at), at_scroll_position: C::UITableViewScrollPositionMiddle, animated: false)
      wait
    end
  end

  # Somebody can choose another size in the iPhone's Control Center while the settings are open.
  def test_another_size_of_text_cuts_off_no_row_of_the_open_settings_and_leaves_each_heading
    an_owner do
      @tabs.show_settings
      wait(0.8)
      table = sheet.table_view
      scroll_to_the_end
      [-> { largest_text }, -> { as_usual }].each do |change|
        change.call
        wait(0.8)

        assert_equal [[], []], [wrong_headings_in(table), shown_in(table).last]
        # The table keeps no place at its end, since it only guesses the heights of the rows that it lost.
        scroll_to_the_end
      end

      assert_includes shown_in(table).first, titles_in(table).last
      scroll_to_section(table, "Calendar")
      text_of(C::UIContentSizeCategoryExtraExtraExtraLarge)
      wait(0.8)

      assert_includes shown_in(table).first, Looking.at(@counter.house.pickup_calendar).title
      assert_empty shown_in(table).last
    end
  end

  # Begins an order, and types on its cake.
  def write_on_cake(tiers: 1)
    @tabs.new_order
    wait(0.8)
    filled.tiers = tiers
    sheet.show
    # The panel for the format is in front of it later.
    @order = sheet
    cake = views.grep(Bakery::IOS::CakeWriting).first
    before = cake.text.font.point_size
    cake.write
    wait(1.2)
    [cake, before]
  end

  def test_a_message_is_typed_on_the_cake_itself
    cake, = write_on_cake

    assert_predicate cake.text, :first_responder?
    assert_operator place(cake.text.input_accessory_view_controller.view).size.height, :>=, 44
    cake.text.insert_text("Welcome Back, Wren")

    assert_equal "Welcome Back, Wren", sheet.draft.message
    assert_operator cake.text.size_that_fits(C::CGSize[1000, 1000]).width, :<=, cake.text.bounds.size.width
    cake.text.delegate.text_view(cake.text, should_change_text_in_range: C::NSRange[0, 18], replacement_text: "Welcome\nHome")

    assert_equal "Welcome Home", sheet.draft.message
    cake.text.delegate.text_view(cake.text, should_change_text_in_range: C::NSRange[12, 0], replacement_text: "\n")

    refute_predicate cake.text, :first_responder?
    # The row of the message is under those of the cake.
    sheet.table_view.scroll_to_row_at_index_path(C::NSIndexPath.index_path_for_row(0, in_section: 2), at_scroll_position: C::UITableViewScrollPositionMiddle, animated: false)
    wait

    assert_equal "Welcome Home", labeled("Message on the cake").text.to_s
    type("Message on the cake", "Good Luck")

    assert_equal "Good Luck", cake.text.text.to_s
  end

  # What the format panel hands on for a choice of somebody's.
  Choice = Data.define(:change_type, :color, :formatting_style_key)

  def choose(type, color = nil, style: nil)
    panel = @order.presented_view_controller
    panel.delegate.text_formatting_view_controller(panel, did_change_value: Choice.new(type, color, style))
  end

  def test_words_on_the_cake_get_a_look_from_the_system_s_panel
    cake, = write_on_cake(tiers: 5)
    cake.text.insert_text("Happy 🎂 Wren")
    cake.text.selected_range = C::NSRange[9, 4]
    large = cake.text.font.point_size
    views(cake.text.input_accessory_view_controller.view).find { |view| view.accessibility_label.to_s == "Format" }.send_actions_for_control_events(C::UIControlEventPrimaryActionTriggered)
    wait(1.5)

    assert_kind_of C::UITextFormattingViewController, @order.presented_view_controller
    choose(C::UITextFormattingViewControllerFormattingStyleChangeType, style: "bold")
    choose(C::UITextFormattingViewControllerIncreaseFontSizeChangeType)
    choose(C::UITextFormattingViewControllerTextColorChangeType, C::UIColor.red_color)
    look = @order.draft.look.pieces.last

    assert_equal ["Wren", true, 1.25, 1.0], [look.words, look.bold?, look.size, look.color.red]
    assert_operator cake.text.text_storage.attributes_at_index(9, effective_range: nil)[C::NSFontAttributeName].point_size, :>, large * 0.6
    choose(C::UITextFormattingViewControllerFormattingStyleChangeType, style: "plain")

    refute_predicate @order.draft.look.pieces.last, :bold?
    panel = @order.presented_view_controller
    panel.delegate.text_formatting_did_finish(panel)
    wait(1.5)

    assert_nil @order.presented_view_controller
    assert_equal ["Happy 🎂 Wren", [9, 4]], [cake.text.text.to_s, cake.text.selected_range.then { |range| [range.location, range.length] }]
  end

  # What the words on the cake have, and what the panel marks.
  def styles
    piece = @order.draft.look.pieces.last
    [[piece.bold?, piece.italic?, piece.underline?], @order.presented_view_controller.formatting_descriptor.formatting_style_key&.to_s]
  end

  # The panel's row of styles has room for four on an iPhone, and hints at no more.
  def test_styles_from_the_panel_go_together_until_somebody_chooses_plain
    cake, = write_on_cake
    cake.text.insert_text("Happy Wren")
    cake.text.selected_range = C::NSRange[6, 4]
    cake.text.format
    wait(1.5)

    assert_equal %w[Plain Bold Italic Underline], @order.presented_view_controller.configuration.formatting_styles.to_a.map { |style| style.title.to_s }
    assert_equal [[false, false, false], "plain"], styles
    chosen = %w[bold underline italic plain].map do |style|
      choose(C::UITextFormattingViewControllerFormattingStyleChangeType, style:)
      styles
    end

    assert_equal [[[true, false, false], "bold"], [[true, false, true], "underline"], [[true, true, true], "italic"], [[false, false, false], "plain"]], chosen
    assert_equal ["Happy Wren"], @order.draft.look.pieces.map(&:words)
  end

  # A keyboard on a cable, and VoiceOver, get there without the bar.
  def test_the_look_of_words_takes_no_finger
    cake, = write_on_cake
    cake.text.insert_text("Happy Wren")
    cake.text.selected_range = C::NSRange[6, 4]
    cake.text.make_bold(nil)

    assert_equal [["Happy ", false], ["Wren", true]], @order.draft.look.pieces.map { |piece| [piece.words, piece.bold?] }
    cake.text.make_bold(nil)

    assert_equal ["Happy Wren"], @order.draft.look.pieces.map(&:words)
    assert_equal %w[b i t u], cake.text.key_commands.map { |command| command.input.to_s }.sort
    assert_equal ["Format"], cake.text.accessibility_custom_actions.map { |action| action.name.to_s }
    assert cake.text.format_aloud
    wait(1.5)

    assert_kind_of C::UITextFormattingViewController, @order.presented_view_controller
  end

  def test_what_somebody_chose_is_whole_after_they_turned_the_phone_with_the_panel_open
    cake, = write_on_cake(tiers: 5)
    cake.text.insert_text("Happy Wren")
    cake.text.selected_range = C::NSRange[6, 4]
    cake.text.format
    wait(1.5)
    choose(C::UITextFormattingViewControllerFormattingStyleChangeType, style: "bold")
    turn(C::UIInterfaceOrientationMaskLandscapeRight)
    choose(C::UITextFormattingViewControllerTextColorChangeType, C::UIColor.red_color)
    panel = @order.presented_view_controller
    panel.delegate.text_formatting_did_finish(panel)
    wait(1.5)

    assert_equal [["Happy ", false, nil], ["Wren", true, 1.0]], @order.draft.look.pieces.map { |piece| [piece.words, piece.bold?, piece.color&.red] }
    assert_equal [6, 4], cake.text.selected_range.then { |range| [range.location, range.length] }
  ensure
    turn(C::UIInterfaceOrientationMaskPortrait)
  end

  # On an iPhone, the bar above the keyboard has no room there, so a menu, a key, and VoiceOver lead to
  # the panel. An iPad has the bar, however somebody holds it.
  def test_the_way_to_the_panel_and_the_message_beside_it_held_sideways
    turn(C::UIInterfaceOrientationMaskLandscapeRight)
    [false, true].each do |large|
      largest_text if large
      cake, = write_on_cake(tiers: 5)
      cake.text.insert_text("Happy Wren")

      assert_equal %w[b i t u], cake.text.key_commands.map { |command| command.input.to_s }.sort
      assert_equal ["Format"], cake.text.accessibility_custom_actions.map { |action| action.name.to_s }
      assert_equal cake.text.low? ? ["Format…", "Cut"] : ["Cut", "Format…"], menu_of(cake.text), "the menu's first page lacks the way to the panel"
      cake.text.format_aloud
      wait(1.5)

      assert_kind_of C::UITextFormattingViewController, @order.presented_view_controller
      assert_message_beside_the_panel(cake, large ? "in the largest text" : "in the usual text")
      close
    end
  ensure
    turn(C::UIInterfaceOrientationMaskPortrait)
  end

  # Where the line of the message is, from the top of the window to its foot.
  def line(text)
    top = place(text).origin.y + text.text_container_inset.top
    [top, top + text.text_storage.size.height]
  end

  # The panel is a sheet at the foot of an iPhone, and on an iPad a popover anywhere around the message.
  def assert_message_beside_the_panel(cake, after)
    top, bottom = line(cake.text)
    text, panel = [cake.text, @order.presented_view_controller.view].map { |view| place(view) }
    apart = bottom <= panel.origin.y + 0.5 || top >= panel.origin.y + panel.size.height - 0.5 ||
            text.origin.x + text.size.width <= panel.origin.x + 0.5 || text.origin.x >= panel.origin.x + panel.size.width - 0.5

    assert apart, "the panel covers the message #{after}: #{[top, bottom]} of #{[text.origin.x, text.size.width]}, #{[panel.origin, panel.size].flat_map(&:to_a)}"
    assert_operator top, :>=, end_of(@order.navigation_controller.navigation_bar) - 0.5, "the title covers the message #{after}"
    assert_operator end_of(cake.text), :>=, bottom - 0.5, "the text view cuts the message off #{after}"
  end

  def test_the_whole_line_shows_above_the_panel_in_every_font_and_size
    turn(C::UIInterfaceOrientationMaskLandscapeRight)
    ["Snell Roundhand", "Zapfino"].each do |font|
      cake, = write_on_cake(tiers: 5)
      filled.font = font
      sheet.show
      cake.text.insert_text("Jiggly gypqj")
      cake.text.selected_range = C::NSRange[0, 6]
      cake.text.format
      wait(1.5)
      assert_message_beside_the_panel(cake, "in #{font}")
      2.times { choose(C::UITextFormattingViewControllerIncreaseFontSizeChangeType) }
      choose(C::UITextFormattingViewControllerFormattingStyleChangeType, style: "underline")
      wait(1.0)
      assert_message_beside_the_panel(cake, "with larger words in #{font}")
      close
    end
  ensure
    turn(C::UIInterfaceOrientationMaskPortrait)
  end

  def test_a_message_that_shows_above_the_panel_stays_where_it_was
    turn(C::UIInterfaceOrientationMaskLandscapeRight)
    cake, = write_on_cake
    cake.text.insert_text("Happy Wren")
    before = line(cake.text)
    cake.text.format
    wait(1.5)

    before.zip(line(cake.text)) { |was, is| assert_in_delta was, is, 0.5 }
  ensure
    turn(C::UIInterfaceOrientationMaskPortrait)
  end

  # How far down somebody scrolled the sheet.
  def scrolled = sheet.table_view.then { |table| table.content_offset.y + table.adjusted_content_inset.top }

  def close_the_panel
    panel = @order.presented_view_controller
    panel.delegate.text_formatting_did_finish(panel)
    wait(1.5)
  end

  def test_the_sheet_is_where_it_was_once_the_panel_is_closed
    moved = [C::UIInterfaceOrientationMaskPortrait, C::UIInterfaceOrientationMaskLandscapeRight].product([true, false]).filter_map do |mask, types|
      turn(mask)
      cake, = write_on_cake(tiers: 5)
      cake.text.insert_text("Happy Wren")
      unless types
        cake.text.resign_first_responder
        sheet.table_view.set_content_offset(C::CGPoint[0.0, 60.0 - sheet.table_view.adjusted_content_inset.top], animated: false)
      end
      wait(1.0)
      before = scrolled
      cake.text.format_aloud
      wait(1.5)
      close_the_panel

      assert_equal types, cake.text.first_responder?, "whether the keyboard is there"
      after = scrolled
      close
      # Half a second after the keyboard is back, UIKit scrolls some points for room below the cursor.
      [mask, types, before, after] unless (before - after).abs < (types ? 5 : 1)
    end

    assert_empty moved
  ensure
    turn(C::UIInterfaceOrientationMaskPortrait)
  end

  # What is there is as large as it was, unless the panel needs the room. A text view's own font
  # is that of what would be typed next, so these measure the letters that are there.
  def test_the_cake_is_as_large_as_before_once_the_panel_is_closed_or_the_phone_upright
    turn(C::UIInterfaceOrientationMaskLandscapeRight)
    cake, = write_on_cake(tiers: 5)
    cake.text.insert_text("Happy Wren")
    large = cake.text.text_storage.size.height
    cake.text.format
    wait(1.5)

    beside_the_panel = cake.text.low? ? :< : :==

    assert_operator cake.text.text_storage.size.height, beside_the_panel, large
    @order.presented_view_controller.delegate.text_formatting_did_finish(@order.presented_view_controller)
    wait(1.5)
    cake.write
    wait(1.0)

    assert_in_delta large, cake.text.text_storage.size.height
    turn(C::UIInterfaceOrientationMaskPortrait)
    upright = cake.text.text_storage.size.height
    cake.text.format
    wait(1.5)

    assert_in_delta upright, cake.text.text_storage.size.height
    turn(C::UIInterfaceOrientationMaskLandscapeRight)

    assert_operator cake.text.text_storage.size.height, beside_the_panel, large
    turn(C::UIInterfaceOrientationMaskPortrait)

    assert_in_delta upright, cake.text.text_storage.size.height
  ensure
    turn(C::UIInterfaceOrientationMaskPortrait)
  end

  def test_the_message_stays_above_the_panel_however_the_phone_is_turned
    cake, = write_on_cake(tiers: 5)
    cake.text.insert_text("Happy Wren")
    cake.text.format
    wait(1.5)
    [["once it is turned", C::UIInterfaceOrientationMaskLandscapeRight], [nil, C::UIInterfaceOrientationMaskPortrait], ["once it is turned back", C::UIInterfaceOrientationMaskLandscapeRight]].each do |after, mask|
      turn(mask)
      assert_message_beside_the_panel(cake, after) if after
    end
  ensure
    turn(C::UIInterfaceOrientationMaskPortrait)
  end

  # VoiceOver's action doesn't take a keyboard first, which would have scrolled the sheet.
  def test_the_message_is_above_the_panel_for_whoever_was_not_typing
    turn(C::UIInterfaceOrientationMaskLandscapeRight)
    cake, = write_on_cake(tiers: 5)
    cake.text.insert_text("Happy Wren")
    cake.text.resign_first_responder
    sheet.table_view.set_content_offset(C::CGPoint[0.0, -sheet.table_view.adjusted_content_inset.top], animated: false)
    wait(1.0)
    cake.text.format_aloud
    wait(1.5)

    assert_message_beside_the_panel(cake, "that VoiceOver opened")
  ensure
    turn(C::UIInterfaceOrientationMaskPortrait)
  end

  # What a menu of a text has, once the text view's delegate added to what the system suggests.
  def menu_of(text)
    cut = C::UIAction.action_with_title("Cut", image: nil, identifier: nil, handler: ->(_action) {})
    menu = text.delegate.text_view(text, edit_menu_for_text_in_ranges: [], suggested_actions: [cut])
    menu.children.to_a.map { |element| element.title.to_s }
  end

  def test_the_menu_of_words_ends_with_the_format_where_the_bar_has_a_button_for_it
    cake, = write_on_cake
    cake.text.insert_text("Happy Wren")

    assert_equal ["Cut", "Format…"], menu_of(cake.text)
  end

  def test_the_letters_on_a_cake_of_many_tiers_are_large_while_somebody_types_them
    cake, before = write_on_cake(tiers: 9)

    assert_operator before, :<, 17
    assert_operator cake.text.font.point_size, :>, 20
    cake.text.resign_first_responder
    wait(1)

    assert_in_delta before, cake.text.font.point_size
  end

  # Where the keyboard begins, with the bar above it, once the block has had it come. An iPad with a
  # keyboard on a cable shows the bar alone, and tells nobody of it.
  def keyboard_after
    top = nil
    center = C::NSNotificationCenter.default_center
    token = center.add_observer_for_name(C::UIKeyboardDidShowNotification, object: nil, queue: nil) { |note| top = note.user_info[C::UIKeyboardFrameEndUserInfoKey].cg_rect_value.origin.y }
    yield
    top ||= @order.view.convert_rect(@order.view.keyboard_layout_guide.layout_frame, to_view: nil).origin.y if C::UIDevice.current_device.user_interface_idiom == C::UIUserInterfaceIdiomPad
    top || flunk("no keyboard came")
  ensure
    center.remove_observer(token)
  end

  # An iPad whose apps are in windows refuses this, and stays as somebody holds it (iPadOS 27.2.1).
  def turn(mask)
    wish = C::UIWindowSceneGeometryPreferencesIOS.alloc.init_with_interface_orientations(mask)
    self.class.window.window_scene.request_geometry_update_with_preferences(wish, error_handler: nil)
    wait(1.5)
  end

  def test_the_keyboard_covers_nothing_of_a_message_that_somebody_types_on_the_cake
    [C::UIInterfaceOrientationMaskPortrait, C::UIInterfaceOrientationMaskLandscapeRight].each do |mask|
      turn(mask)
      cake = nil
      top = keyboard_after { cake, = write_on_cake(tiers: 5) }

      assert_operator end_of(cake.text), :<=, top + 1
      # UIKit puts a view on whole pixels, which are a third of a point high.
      assert_operator place(cake.text).origin.y + cake.text.text_container_inset.top, :>=, end_of(@order.navigation_controller.navigation_bar) - 0.5
      close
    end
  ensure
    turn(C::UIInterfaceOrientationMaskPortrait)
  end

  # The letters of some fonts are so tall that the cake has to be smaller for them.
  def test_the_title_and_the_keyboard_cover_nothing_of_tall_letters
    turn(C::UIInterfaceOrientationMaskLandscapeRight)
    [1, 5].each do |tiers|
      cake = nil
      top = keyboard_after { cake, = write_on_cake(tiers:) }
      filled.font = "Zapfino"
      sheet.show
      cake.text.insert_text("Fay")
      wait(1.0)
      first, last = line(cake.text)

      assert_operator first, :>=, end_of(@order.navigation_controller.navigation_bar) - 0.5, "the title covers the letters"
      assert_operator last, :<=, top + 0.5, "the keyboard covers the letters"
      cake.text.resign_first_responder
      wait(1.0)

      assert_in_delta 0.0, scrolled, 1.0
      close
    end
  ensure
    turn(C::UIInterfaceOrientationMaskPortrait)
  end

  def test_a_name_has_all_of_its_field_until_somebody_ordered_with_such_a_name
    @tabs.new_order
    wait(0.8)
    type("Name", "Ansel Birch")

    assert_equal C::UITextFieldViewModeNever, labeled("Name").right_view_mode
    type("Name", "Imogen")

    assert_equal C::UITextFieldViewModeAlways, labeled("Name").right_view_mode
  end

  ANEW = "The cake has to be baked anew, since the order changed after the first one went into the oven. The ingredients of the first cake are used up."

  # The texts of the labels in the part of a table that nothing covers.
  def in_sight(table)
    whole = table.safe_area_layout_guide.layout_frame.then { |frame| table.convert_rect(frame, to_view: self.class.window) }
    views(table).grep(C::UILabel).select { |label| !label.hidden? && place(label).origin.y >= whole.origin.y - 1 && end_of(label) <= whole.origin.y + whole.size.height + 1 }.map { |label| label.text.to_s }
  end

  # The text shows right where somebody changes the cake, in any size, and before they are done.
  def test_whoever_changes_a_cake_that_was_baked_reads_so_in_the_sheet_and_on_the_order
    id = order("Imogen Vale").id
    [-> {}, -> { largest_text }].each do |size|
      size.call
      @tabs.present(Bakery::IOS::DraftSheet.for(@counter.house, @counter.house.draft(id), Bakery::IOS::OrderFields))
      wait(0.8)
      table = sheet.table_view
      table.scroll_to_row_at_index_path(C::NSIndexPath.index_path_for_row(0, in_section: 1), at_scroll_position: C::UITableViewScrollPositionTop, animated: false)
      wait(0.8)

      refute_includes in_sight(table), ANEW
      stepper = labeled("Tiers")
      stepper.value += 1
      stepper.send_actions_for_control_events(C::UIControlEventValueChanged)
      wait(1.0)

      assert_includes in_sight(table), ANEW
      stepper.value -= 1
      stepper.send_actions_for_control_events(C::UIControlEventValueChanged)
      wait(1.0)

      refute_includes in_sight(table), ANEW
      close
    end
    as_usual
    first = order("Imogen Vale")
    @counter.house.form(id).first.tiers(first.cake.tiers + 1)
    @tabs.open(id)
    wait(0.8)

    assert_includes views(opened.view).grep(C::UILabel).map { |label| label.text.to_s }, ANEW
    @counter.history.manager.undo
    wait

    refute_includes views(opened.view).grep(C::UILabel).map { |label| label.text.to_s }, ANEW
    assert_equal [first.stage, first.cake.tiers], order("Imogen Vale").then { |now| [now.stage, now.cake.tiers] }
  end

  # A warning about the customer stands above the flavors, and can be out of sight while somebody chooses
  # them.
  def test_nobody_takes_an_order_before_they_could_see_its_warning
    warning = "Ansel Birch is allergic to milk, which this cake contains."
    [-> {}, -> { largest_text }].each_with_index do |size, before|
      size.call
      @tabs.new_order
      wait(0.8)
      type("Name", "Ansel Birch")
      table = sheet.table_view
      table.scroll_to_row_at_index_path(C::NSIndexPath.index_path_for_row(0, in_section: 4), at_scroll_position: C::UITableViewScrollPositionBottom, animated: false)
      wait(0.8)
      filled.allergies.toggle("Milk")
      sheet.show
      wait(0.8)

      assert_equal [[warning], false], [sheet.draft.warnings.grep(/milk/), in_sight(table).include?(warning)]
      sheet.done(nil)
      wait(0.8)

      assert_equal before, records.orders.all.count { |order| order.customer.name == "Ansel Birch" }
      assert(in_sight(table).any? { |words| words.end_with?("#{warning}\nThe order waits for you to read this. Choose the check mark again to go on.") })
      sheet.done(nil)
      wait(0.8)

      assert_equal before + 1, records.orders.all.count { |order| order.customer.name == "Ansel Birch" }
    end
  end

  # Right under the field, so nobody waits for it or goes elsewhere first.
  def test_the_warning_of_an_allergy_shows_under_its_field_at_once
    @tabs.new_order
    wait(0.8)
    type("Name", "Ansel Birch")
    labeled("Allergies").menu.children.to_a.find { |one| one.title.to_s == "Milk" }.perform_with_sender(nil, target: nil)
    wait

    assert_includes in_sight(sheet.table_view), "Ansel Birch is allergic to milk, which this cake contains."
    sheet.done(nil)
    wait(0.8)

    assert order("Ansel Birch")
  end

  # What the bar above the tabs says of the oven, as far as it isn't cut off.
  def glance
    button = labels_of_the_glance or return
    label = button.title_label
    whole = label.text_rect_for_bounds(C::CGRect[0.0, 0.0, 10_000.0, 100.0], limited_to_number_of_lines: 1).size.width
    [label.text.to_s, label.bounds.size.width + 1 >= whole]
  end

  def labels_of_the_glance = views(@tabs.view).grep(C::UIButton).find { |button| button.accessibility_label.to_s.start_with?("Oven. ") }

  # An iPad gives the bar the room that it asks for as it comes, and an iPhone all that there is.
  def test_the_minutes_of_the_oven_show_above_the_tabs_whatever_follows
    pad = Bakery::IOS::Kit.pad?
    advance(order("Tobias Marsh").id)
    wait(1.0)

    assert_match(/\A\d+ min left, Tobias Marsh\z/, glance.first)
    assert glance.last
    { "a longer name" => -> { records.write("Change of Name", { ["customer", order("Tobias Marsh").customer.id] => { "name" => "Tobias Bartholomew Marsh-Pemberton" } }) }, "larger text" => -> { largest_text } }.each do |what, change|
      change.call
      wait(1.0)
      label = labels_of_the_glance.title_label
      minutes = label_of(glance.first[/\A\d+ min left/], label.font).size_that_fits(C::CGSize[10_000.0, 100.0]).width

      assert glance.last, what if pad
      assert_operator label.bounds.size.width, :>=, minutes, what
    end
  end

  # Only a finger makes an iPhone's bar small, so the test says so for UIKit.
  def test_a_small_bar_says_the_minutes_alone
    advance(order("Tobias Marsh").id)
    wait(1.0)
    content = labels_of_the_glance.superview
    content.trait_overrides.tab_accessory_environment = C::UITabAccessoryEnvironmentInline
    wait

    assert_match(/\A\d+ min\z/, glance.first)
    assert_match(/Tobias Marsh/, labels_of_the_glance.accessibility_label.to_s)
    content.trait_overrides.tab_accessory_environment = C::UITabAccessoryEnvironmentRegular
    wait

    assert_match(/ min left, Tobias Marsh\z/, glance.first)
  end

  # As after a damaged part of the file took them, or before the bakery that somebody was let into has come.
  def test_a_bakery_without_a_flavor_shows_every_screen_and_says_what_a_cake_needs
    records.write("Drop Flavor", records.flavors.all.to_h { |flavor| [["flavor", flavor.id], { "here" => nil }] })
    test_every_tab_opens
    test_the_tabs_get_ready_while_nobody_does_anything
    [-> { @tabs.new_order }, -> { @tabs.edit_showpiece }].each do |begin_one|
      begin_one.call
      wait(0.8)

      assert_equal ["A Cake Needs a Flavor", ["New Flavor", "Put Back", "Not Now"]], [@tabs.front.title.to_s, @tabs.front.actions.to_a.map { |action| action.title.to_s }]
      close
    end
    @tabs.new_order(showpiece: records.showpieces.all.first.id)
    wait(0.8)

    assert_equal records.showpieces.all.first.cake.flavors, filled.flavors.chosen
    close
    only_look
    test_every_tab_opens
  end

  def test_nobody_is_offered_to_add_what_is_on_its_way_from_icloud
    @folder.close
    @folder = Bakery::Folder.new(File.join(@place, "Guest"))
    show(BakeryParts.share(records, FakeSharing.new(:arriving)))
    test_every_tab_opens
    @tabs.new_order
    wait(0.8)

    assert_equal ["A Cake Needs a Flavor", ["OK"]], [@tabs.front.title.to_s, @tabs.front.actions.to_a.map { |action| action.title.to_s }]
    close
    @tabs.show_settings
    wait(0.8)
    %w[Flavors Ingredients].each do |page|
      follow(page)

      assert_equal ["On Its Way from iCloud"], texts(sheet)
      sheet.navigation_controller.pop_view_controller_animated(false)
      wait
    end
  end

  # An iPhone has a button in the bar of Today, and an iPad the bar above the tabs.
  def test_the_oven_can_be_set_while_nothing_bakes_also_held_sideways
    [-> {}, -> { held_sideways }].each do |position|
      position.call
      wait

      assert_nil Looking.at(@counter.house.baking).next_out
      if Bakery::IOS::Kit.pad?
        assert_equal ["The Oven Is Empty", true], glance
        labels_of_the_glance.send_actions_for_control_events(C::UIControlEventPrimaryActionTriggered)
      else
        today.navigation_item.left_bar_button_items.to_a.last.primary_action.perform_with_sender(nil, target: nil)
      end
      wait(0.8)

      assert_kind_of Bakery::IOS::OvenSheet, sheet
      assert(views(sheet.view).any? { |view| view.is_a?(C::UIPickerView) && view.user_interaction_enabled? })
      close
    end
  end

  def today = @tabs.selected_view_controller.view_controller_for_column(C::UISplitViewControllerColumnPrimary).top_view_controller

  # The line under the title says how the sharing stands, where somebody has to do something.
  def test_today_says_its_title_and_the_day_at_every_size_of_text = assert_empty(sizes_without_a_title)

  # The button that shows them takes no room from the title.
  def test_today_says_the_same_while_others_are_in_the_bakery
    wren do |screens, _cloud, invitation, _invitations, _bakery|
      screens.accept(invitation)
      wait(1.0)
      close

      refute_nil together
      assert_empty sizes_without_a_title
    end
  end

  # Once somebody scrolls, the large title goes into the bar, where the buttons are.
  def test_the_title_in_the_bar_has_the_same_room_while_others_are_in_the_bakery
    wren do |screens, _cloud, invitation, _invitations, _bakery|
      screens.accept(invitation)
      wait(1.0)
      close
      take_orders_for_today(14)
      squeezed = SIZES.reject do |size|
        text_of(size)
        wait(0.8)
        scroll_today(400.0)
        room = title_in_the_bar
        there = together
        there&.hidden = true
        wait(0.8)
        alone = title_in_the_bar
        there&.hidden = false
        scroll_today(0.0)
        # It is there again for whoever comes back to the top.
        refute_nil together
        room.keys == ["Today", today.navigation_item.subtitle.to_s] && room == alone
      end

      assert_empty squeezed.map(&:to_s)
    end
  end

  def take_orders_for_today(count)
    records = @counter.house.instance_variable_get(:@records)
    now = Time.now
    count.times { |at| OrderParts.take(records, history: @counter.history).call(customer: Bakery::Customer.new(name: "Guest #{at}"), pickup: Time.new(now.year, now.month, now.day, 23, 45), allergy_free: true) }
    wait(1.0)
  end

  # Goes so many points down the list, from its top. The bar gets higher only for whoever pulls the list
  # further down than that, as a finger does.
  def scroll_today(points)
    list = today.collection_view
    list.set_content_offset(C::CGPoint[0.0, points.zero? ? -400.0 : points], animated: false)
    wait(0.8)
    list.set_content_offset(C::CGPoint[0.0, points - list.adjusted_content_inset.top], animated: false)
    wait(0.8)
  end

  # The words in the bar, without those under it, with how wide each may be there.
  def title_in_the_bar
    bar = today.navigation_controller.navigation_bar
    labels = views(bar).grep(C::UILabel).reject { |label| label.hidden? || label.text.to_s.match?(/\A\d*\z/) }
    labels.select { |label| end_of(label) <= place(bar).origin.y + 54 }.sort_by { |label| place(label).origin.y }.to_h { |label| [label.text.to_s, label.bounds.size.width.round] }
  end

  def sizes_without_a_title
    wanted = ["Today", today.navigation_item.subtitle.to_s]
    missing = SIZES.reject do |size|
      text_of(size)
      wait(0.8)
      shown = views(today.navigation_controller.view).grep(C::UILabel).reject(&:hidden?).map { |label| label.text.to_s }
      (wanted - shown).empty?
    end
    missing.map(&:to_s)
  end

  def test_the_oven_and_the_settings_open
    advance(order("Tobias Marsh").id)
    @tabs.show_oven
    wait(0.8)
    close
    @tabs.show_settings
    wait(0.8)

    assert_kind_of Bakery::IOS::FormScreen, sheet
  end

  def test_the_settings_lead_to_the_privacy_policy
    opened = []
    opening = Bakery::IOS::Kit.method(:open_page)
    Bakery::IOS::Kit.define_singleton_method(:open_page) { |address| opened << address }
    @tabs.show_settings
    wait(0.8)
    privacy = Looking.at(@counter.house.settings).privacy
    follow(privacy.title)

    assert_includes texts(sheet), privacy.text
    assert_equal [privacy.address], opened
  ensure
    Bakery::IOS::Kit.define_singleton_method(:open_page, opening) if opening
  end

  def test_a_result_of_the_search_shows_its_customer_and_its_showpiece
    @tabs.show_customer(order("Tobias Marsh").customer.id)
    wait(0.8)

    assert_kind_of Bakery::IOS::CustomerScreen, @tabs.selected_view_controller.open_screen
    @tabs.show_showpiece(records.showpieces.all.first.id)
    wait(0.8)

    assert_kind_of Bakery::IOS::Showcase, sheet
  end

  def test_a_search_that_goes_on_in_the_app_is_in_the_app_s_own
    @tabs.search_for("Tobias Marsh")
    wait(0.8)
    list = @tabs.selected_view_controller.view_controller_for_column(C::UISplitViewControllerColumnPrimary).top_view_controller

    assert_equal "Tobias Marsh", list.navigation_item.search_controller.search_bar.text.to_s
    assert_equal ["Tobias Marsh"], list.collection_view.visible_cells.to_a.map { |cell| cell.content_configuration.text.to_s }.uniq
  end

  # iOS can start the app for the answer alone.
  def test_an_answer_opens_the_bakery_without_a_window
    Bakery::IOS.pass_on_the_answer
    wait(1.0)

    assert Bakery::IOS.bakery.sharing
  end

  # The settings of a device whose notifications `system` shows.
  def show_settings_with(system)
    history = Bakery::UndoHistory.new
    staff = Bakery::RemindStaff.new(system, Bakery::Presenters::ElsewherePresenter.new).tap { |one| one.about(@folder.records) }
    @counter = Bakery::IOS::Counter.new(Bakery::House.new(@folder.records, history:, reminders: staff, presenters: Bakery::Presenters::Phone.new), history)
    self.class.window.root_view_controller = @tabs = Bakery::IOS::Tabs.for(@counter)
    @tabs.show_settings
    wait(0.8)
    sheet.table_view.scroll_to_row_at_index_path(C::NSIndexPath.index_path_for_row(0, in_section: 4), at_scroll_position: C::UITableViewScrollPositionTop, animated: false)
    wait
  end

  # Somebody types a name for a new order as a cake gets done. Gives what tells them.
  def told_while_typing
    clock = Time.now
    system = FakeNotifications.new(-> { clock }, standing: :allowed, wishes: { "cakes" => true })
    show_settings_with(system)
    close
    id = order("Tobias Marsh").id
    records.write("New Order", { ["order", id] => { "sample" => nil } })
    yield if block_given?
    @tabs.new_order
    wait(0.8)
    labeled("Name").become_first_responder
    wait
    advance(id)
    clock += 86_000
    records.clock.define_singleton_method(:now) { clock }
    system.tell_the_app
    wait
    surface or flunk("nothing tells them")
  end

  def surface = self.class.window.subviews.to_a.find { |view| view.is_a?(Bakery::IOS::DueBanner::Surface) }

  def test_whoever_types_is_told_of_a_cake_and_goes_on_typing
    said = views(told_while_typing).grep(C::UIButton).map { |button| button.configuration }.flat_map { |look| [look&.title, look&.subtitle].compact.map(&:to_s) }

    assert_equal ["A Cake Is Done", "It’s Out", "More Minutes"], said.grep(/Cake|Out|More/) - said.grep(/Tobias/)
    assert_predicate labeled("Name"), :first_responder?
    views(surface).grep(C::UIButton).find { |button| button.configuration&.title.to_s == "It’s Out" }.send_actions_for_control_events(C::UIControlEventPrimaryActionTriggered)
    wait

    assert_nil surface
    assert_empty Looking.at(@counter.house.order(order("Tobias Marsh").id)).answers
  ensure
    @tabs.let_go
  end

  def test_what_tells_somebody_covers_no_screen_and_leaves_room_in_the_largest_text
    top = place(told_while_typing { largest_text }).then { |rect| rect.origin.y + rect.size.height }

    assert_operator top, :<=, place(labeled("Name")).origin.y
    assert_operator top, :<=, place(sheet.navigation_controller.navigation_bar).origin.y
    assert_operator place(surface).size.height, :<, self.class.window.bounds.size.height / 2
    controller, reminders = @counter.house.reminders
    controller.look_at_due
    controller.put_away(reminders.due.first.id)
    wait

    assert_in_delta 0, @tabs.additional_safe_area_insets.top
  ensure
    @tabs.let_go
  end

  def flip(label)
    labeled(label).on = !labeled(label).on?
    labeled(label).send_actions_for_control_events(C::UIControlEventValueChanged)
    wait
  end

  def test_somebody_chooses_what_to_hear_of
    system = FakeNotifications.new(-> { Time.now })
    show_settings_with(system)

    assert_equal 0, system.asked
    flip("When a cake is done")
    flip("Before a pickup")

    assert_equal [1, true, true], [system.asked, *["When a cake is done", "Before a pickup"].map { |label| labeled(label).on? }]
    type("Tell me, in hours before the pickup", "1 1/2")
    labeled("Tell me, in hours before the pickup").send_actions_for_control_events(C::UIControlEventEditingDidEnd)

    assert_equal 90, system.wishes["ahead"]
  end

  def test_whoever_refuses_notifications_reads_where_to_allow_them
    system = FakeNotifications.new(-> { Time.now }).tap { |one| one.says = :refused }
    show_settings_with(system)
    flip("When a cake is done")

    refute_predicate labeled("When a cake is done"), :on?
    assert(views.grep(C::UILabel).any? { |label| label.text.to_s == "Allow Notifications…" })
  end

  PAGES = {
    "index.html" => ["Cakery Help", '<a href="how-to/count-a-shelf.html">Count a shelf</a>'],
    "how-to/count-a-shelf.html" => ["Count a shelf", '<h2 id="lost">What was lost</h2><a href="../index.html">All</a>'],
    "how-to/copy-the-bakery-and-bring-it-back.html" => ["Bring back a copy", "Take a copy of all orders."]
  }.freeze

  # The way to a help with some pages.
  def helping(pages = PAGES)
    folder = File.join(@place, "help")
    pages.each do |path, (title, text)|
      FileUtils.mkdir_p(File.dirname(File.join(folder, path)))
      File.write(File.join(folder, path), "<!DOCTYPE html><html><body><h1>#{title}</h1>#{text}</body></html>")
    end
    File.write(File.join(folder, "pages.json"), JSON.generate(pages.map { |path, (title, text)| { path:, title:, summary: "", headings: "", text: } })) if pages.any?
    Bakery::IOS::Helping.new(self.class.window, Bakery::Around.help(Bakery::ReadHelp.new(folder)))
  end

  # What the page of the help is called that somebody is on.
  def page_of(help) = help.pages.top_view_controller.title.to_s

  def test_an_order_is_as_it_was_after_a_look_into_the_help
    an_owner(help: helping) do |screens|
      @tabs.new_order
      wait(0.8)
      order = sheet
      type("Name", "Ansel Birch")

      assert_includes order.navigation_item.left_bar_button_items.to_a.map { |item| item.title.to_s }, "Cakery Help"
      screens.help.open
      wait(1.0)

      assert_equal [true, "Cakery Help"], [screens.help.open?, page_of(screens.help)]
      screens.help.close
      wait(1.0)

      assert_equal [false, order, "Ansel Birch"], [screens.help.open?, sheet, order.draft.name]
      assert_predicate self.class.window, :key_window?
    end
  end

  def test_the_help_leaves_the_screens_their_room_or_covers_them
    an_owner(help: helping) do |screens|
      screens.help.open
      wait(1.0)
      turn(C::UIInterfaceOrientationMaskLandscapeRight)
      # iOS says so to the delegate of the app's window, whose help is another one.
      screens.help.fit
      wait(1.0)
      whole = self.class.window.window_scene.effective_geometry.coordinate_space.bounds.size
      beside = whole.width >= Bakery::IOS::Helping::WIDTH + Bakery::IOS::Helping::ROOM

      assert_in_delta beside ? whole.width - Bakery::IOS::Helping::WIDTH : whole.width, self.class.window.frame.size.width
      assert_equal beside, screens.help.front_window == self.class.window
      # VoiceOver goes into both where both show.
      assert_equal beside, !screens.help.pages.view.window.accessibility_view_is_modal?
      screens.help.close
      wait(1.0)

      assert_in_delta whole.width, self.class.window.frame.size.width
    end
  ensure
    turn(C::UIInterfaceOrientationMaskPortrait)
  end

  def test_somebody_goes_from_page_to_page_and_back_and_finds_the_page_again
    an_owner(help: helping) do |screens|
      help = screens.help
      help.open
      wait(1.0)
      follow_link(help, "how-to/count-a-shelf.html")

      assert_equal "Count a shelf", page_of(help)
      help.close
      wait(1.0)
      help.open
      wait(1.0)

      assert_equal "Count a shelf", page_of(help)
      help.pages.pop_view_controller_animated(false)

      assert_equal "Cakery Help", page_of(help)
      help.open(:copies)
      wait(0.8)

      assert_equal "Bring back a copy", page_of(help)
    end
  end

  # In the largest text, a line of a window of 800 points has no room for three columns. WebKit takes
  # the size of text from the app, and not from a trait, so the page is told its letters.
  def test_no_table_of_the_help_is_wider_than_its_page_in_the_largest_text
    folder = File.join(__dir__, "../lib/screens/help", Bakery::IOS::Kit.pad? ? "ipad" : "iphone")
    web = C::WKWebView.alloc.init_with_frame(C::CGRect[0.0, 0.0, 800.0, 900.0])
    @tabs.view.add_subview(web)
    tables = Dir[File.join(folder, "reference/*.html")].select { |path| File.read(path, encoding: "UTF-8").include?("<table") }
    wider = tables.flat_map do |path|
      web.load_file_url(C::NSURL.file_url_with_path(path), allowing_read_access_to_url: C::NSURL.file_url_with_path(folder, is_directory: true))
      wait_until { answer(web, "String(location.href.endsWith('/#{File.basename(path)}') && document.querySelector('table') !== null)") == "true" }
      answer(web, "document.body.style.fontSize = '53px'")
      [380.0, 800.0, 900.0, 1000.0].filter_map do |width|
        web.frame = C::CGRect[0.0, 0.0, width, 900.0]
        wait(0.5)
        "#{File.basename(path)} at #{width.to_i}" unless answer(web, "String([...document.querySelectorAll('.wide')].every(one => one.scrollWidth <= one.clientWidth + 1))") == "true"
      end
    end

    refute_empty tables
    assert_empty wider
  ensure
    web&.remove_from_superview
  end

  # What a script of the test's gives in a page, as a text.
  def answer(web, script)
    said = nil
    web.evaluate_java_script(script, completion_handler: ->(value, _error) { said = [value.to_s] })
    wait_until { said }
    said&.first
  end

  # What WebKit says of a tap on a link.
  Tapped = Struct.new(:navigation_type, :request)
  Asked = Struct.new(:url)

  def follow_link(help, path)
    decided = nil
    page = help.pages.top_view_controller
    folder = C::NSURL.file_url_with_path(Bakery::IOS::Kit.looked(page.help).folder, is_directory: true)
    page.web_view(nil, decide_policy_for_navigation_action: Tapped.new(C::WKNavigationTypeLinkActivated, Asked.new(C::NSURL.url_with_string(path, relative_to_url: folder))), decision_handler: ->(policy) { decided = policy })
    wait(0.8)

    assert_equal C::WKNavigationActionPolicyCancel, decided
  end

  def test_the_search_of_the_help_finds_a_page_and_says_when_it_finds_none
    an_owner(help: helping) do |screens|
      screens.help.open
      wait(1.0)
      search = screens.help.pages.top_view_controller.navigation_item.search_controller
      results = search.search_results_controller
      results.look_up("copies")

      assert_equal 1, results.table_view.number_of_rows_in_section(0)
      results.look_up("dragon")

      assert_equal 0, results.table_view.number_of_rows_in_section(0)
      assert_includes views(results.table_view.background_view).grep(C::UILabel).map { |label| label.text.to_s }, "Nothing About “dragon”"
      results.look_up("shelves")
      results.rows.table_view(results.table_view, did_select_row_at_index_path: C::NSIndexPath.index_path_for_row(0, in_section: 0))
      wait(0.8)

      assert_equal "Count a shelf", page_of(screens.help)
    end
  end

  def test_the_settings_lead_to_the_help_and_to_the_page_about_copies
    an_owner(help: helping) do |screens|
      @tabs.show_settings
      wait(0.8)

      assert_includes texts(sheet), "Cakery Help"
      follow("Help with Copies")
      wait

      assert_equal "Bring back a copy", page_of(screens.help)
    end
  end

  def test_an_app_without_pages_offers_no_help
    an_owner(help: helping({})) do |screens|
      @tabs.show_settings
      wait(0.8)

      assert_empty texts(sheet).grep(/Help/)
      close
      @tabs.new_order
      wait(0.8)

      assert_equal 1, sheet.navigation_item.left_bar_button_items.count
      screens.help.open

      refute_predicate screens.help, :open?
    end
  end

  # Somebody who has yet to choose how to begin has no settings.
  def test_the_first_question_has_the_way_to_the_help
    keeper = Bakery::Keeper.new(File.join(@place, "Another"))
    help = helping
    Bakery::IOS::Opening.new(self.class.window, Bakery::Opening.new(Bakery::OpenBakery.new(keeper, sample: nil), presenters: Bakery::Presenters::Phone.new), help:) { flunk "nobody chose yet" }.open
    wait
    page = self.class.window.root_view_controller.top_view_controller

    assert_equal "Welcome to Your Bakery", said_on(page).text.to_s
    assert_equal "Cakery Help", page.navigation_item.right_bar_button_item.title.to_s
  ensure
    help&.let_go
    self.class.window.root_view_controller = @tabs
    keeper&.close
  end

  # What the application's delegate puts into the menu bar, as UIKit would build that.
  class MenuBar
    attr_reader :put

    def initialize(system) = @system = system
    attr_reader :system

    def insert_child_menu(menu, at_start_of_menu_for_identifier:) = @put = [at_start_of_menu_for_identifier.to_s, menu.children.to_a]
  end

  def test_the_help_menu_opens_the_help_where_there_is_one
    delegate = C::UIApplication.shared_application.delegate
    bar, context = [C::UIMenuSystem.main_system, C::UIMenuSystem.context_system].map { |system| MenuBar.new(system) }
    [bar, context].each { |one| delegate.put_help_into(one, Bakery::Around.help(Bakery::ReadHelp.new(helping && File.join(@place, "help")))) }

    assert_nil context.put
    assert_equal [C::UIMenuHelp.to_s, ["Cakery Help", "?"]], [bar.put.first, bar.put.last.first.then { |item| [item.title.to_s, item.input.to_s] }]
    empty = MenuBar.new(C::UIMenuSystem.main_system)
    delegate.put_help_into(empty, Bakery::Around.help(Bakery::ReadHelp.new(File.join(@place, "none"))))

    assert_nil empty.put
  end

  # The one that this program had as iOS started it.
  def test_the_app_starts_with_the_question_of_how_to_begin
    assert_equal ["Welcome to Your Bakery"], [said_on(self.class.first_screen).text.to_s]
  end

  # What iOS hands the app as it opens a window, by the names of UISceneConnectionOptions, where what
  # nobody did is as iOS has it.
  Start = Struct.new(:url_contexts, :user_activities, :cloud_kit_share_metadata) do
    def initialize(url_contexts: nil, user_activities: C::NSSet.set, cloud_kit_share_metadata: nil) = super(url_contexts, user_activities, cloud_kit_share_metadata)
  end

  # An order that isn't of the sample, by its id. The system's search never has one that is.
  def entered_in(records)
    OrderParts.take(records, history: nil).call(customer: Bakery::Customer.new(name: "Bea Stone", phone: "555-0100", allergies: []), pickup: Time.now + 86_400, notes: "", cake: Bakery::Cake.of("Lemon"), allergy_free: true)
    records.orders.all.first.id
  end

  # Opens the app's window as iOS does, by the delegate that the app has, on the bakery of an owner with
  # one order. The block gets what the window shows then, and the id of that order. `before` is called
  # with the id too, and `options` gives the Start.
  def started(invitations: nil, bakeries: nil, before: ->(_shop) {}, options: ->(_id) { Start.new }, **)
    keeper = bakeries ? bakeries.keeper : Bakery::Keeper.new(File.join(@place, "Started"))
    BakeryParts.beginning(keeper.records).call
    id = entered_in(keeper.records)
    before.call(id)
    Bakery::IOS.stand_in(Bakery::Opening.new(Bakery::OpenBakery.new(keeper, sample: nil, bakeries:, invitations:, **), presenters: Bakery::Presenters::Phone.new), invitations) do
      delegate = SceneDelegate.new
      delegate.scene(self.class.window.window_scene, will_connect_to_session: self.class.window.window_scene.session, options: options.call(id))
      wait(1.5)
      yield delegate.window.root_view_controller, id
    ensure
      delegate.window&.root_view_controller&.dismiss_view_controller_animated(false, completion: nil)
      wait
      # iOS lets go of a window only once nobody sees it.
      self.class.window.make_key_and_visible
      delegate.window&.hidden = true
      wait
      delegate.scene_did_disconnect(nil)
    end
  ensure
    keeper&.close
  end

  def test_whoever_taps_the_icon_finds_the_bakery
    started do |tabs, _id|
      assert_kind_of Bakery::IOS::Tabs, tabs
      assert_equal({ "tab" => "Today" }, tabs.place)
    end
  end

  # A program can't make those of UIKit.
  Links = Struct.new(:all_objects)
  Link = Struct.new(:url)

  def test_a_link_opens_the_app_with_its_order
    link = ->(id) { Start.new(url_contexts: Links.new([Link.new(C::NSURL.url_with_string(Bakery::IOS.links.added(id)))])) }
    started(options: link) { |tabs, id| assert_equal id, tabs.place["order"] }
  end

  def test_a_notification_opens_the_app_with_its_order
    system = FakeNotifications.new(-> { Time.now }, standing: :allowed)
    tapped = ->(id) { system.answer(Bakery::RemindStaff::Reminder.new(kind: "pickup", order: id, at: Time.now, by_clock: true, title: "Pickup", text: "A cake"), :open) }
    started(reminders: Bakery::RemindStaff.new(system, Bakery::Presenters::ElsewherePresenter.new), before: tapped) { |tabs, id| assert_equal id, tabs.place["order"] }
  end

  # What the search has is another's here, so that nothing goes into that of the device.
  def test_a_result_of_the_search_opens_the_app_with_its_order
    require_relative "../lib/devices/spotlight"
    chosen = lambda do |id|
      activity = C::NSUserActivity.alloc.init_with_activity_type(C::CSSearchableItemActionType)
      activity.add_user_info_entries_from_dictionary({ C::CSSearchableItemActivityIdentifier => "own/order/#{id}" })
      Start.new(user_activities: C::NSSet.set_with_object(activity))
    end
    started(search: Bakery::KeepSearch.new(FakeIndex.new, FakeRecord.new, Bakery::Presenters::ElsewherePresenter.new), options: chosen) { |tabs, id| assert_equal id, tabs.place["order"] }
  end

  def test_a_page_of_the_help_in_the_search_opens_the_app_at_that_page
    require_relative "../lib/devices/spotlight"
    chosen = lambda do |_id|
      activity = C::NSUserActivity.alloc.init_with_activity_type(C::CSSearchableItemActionType)
      activity.add_user_info_entries_from_dictionary({ C::CSSearchableItemActivityIdentifier => "help/page/how-to/bake-a-cake.html" })
      Start.new(user_activities: C::NSSet.set_with_object(activity))
    end
    started(search: Bakery::KeepSearch.new(FakeIndex.new, FakeRecord.new, Bakery::Presenters::ElsewherePresenter.new), options: chosen) do |tabs, _id|
      help = tabs.counter.help

      assert_equal [true, "how-to/bake-a-cake.html"], [help.open?, help.pages&.top_view_controller&.page&.path]
      assert_equal({ "tab" => "Today" }, tabs.place)
      help.close
    end
  end

  def test_an_invitation_opens_the_app_with_that_bakery
    cloud = FakeCloud.new
    ada = SharingDevice.new(cloud, File.join(@place, "Ada")).begin
    ada.take_order("Ansel Birch")
    ada.run
    bakeries = Bakery::Bakeries.new(File.join(@place, "Wren")) { |membership| FarCloud.new(cloud, "wren", host: membership&.owner) }
    invited = ->(_id) { Start.new(cloud_kit_share_metadata: FakeCloud::Invitations::Invitation.new("ada", "Ada’s Bakery", :change)) }
    started(bakeries:, invitations: FarInvitations.new(cloud, "wren"), options: invited) do |tabs, _id|
      assert_kind_of Bakery::IOS::Tabs, tabs
      assert_equal ["Ansel Birch"], Looking.at(tabs.counter.house.book("All Orders")).lines.map(&:customer)
    end
  ensure
    ada&.folder&.close
  end
end

# The bakery that the app has is one of the tests' too, and not that of the device. Nothing of the
# tests' goes into the search of the device, whatever asks the app for one.
module Bakery::IOS
  class << self
    attr_reader :invitations

    def search = Bakery::KeepSearch.new

    def bakery
      @bakery ||= Bakery::Opening.new(Bakery::OpenBakery.new(Bakery::Keeper.new(Dir.mktmpdir), sample: Bakery::Sample.method(:visit)), presenters: Bakery::Presenters::Phone.new)
    end

    # Has the app open another one while the block runs.
    def stand_in(bakery, invitations)
      before = @bakery
      @bakery = bakery
      @invitations = invitations
      yield
    ensure
      @bakery = before
      @invitations = nil
    end
  end
end

# A test has the app's window show another bakery.
class SceneDelegate
  attr_writer :counter
end

# The tests begin once the app has opened its window as it does for somebody, by the same code. An app
# stays open when they are done, so this says so.
Step::NSNotificationCenter.default_center.add_observer_for_name(Step::UISceneDidActivateNotification, object: nil, queue: nil) do |notification|
  next if PhoneTest.window

  PhoneTest.window = notification.object.delegate.window or next puts("The app opened with nothing on the screen.")
  # A block on the main queue would hold up the ones that end UIKit's transitions.
  Step::NSTimer.scheduled_timer_with_time_interval(0.5, repeats: false) do |_timer|
    PhoneTest.first_screen = PhoneTest.window.root_view_controller
    Minitest.run
    puts "The bakery's tests are done"
  end
end
require_relative "../main"
