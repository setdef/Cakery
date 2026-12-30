# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "pantry_parts"
require_relative "support/windows"
require "minitest/autorun"
require_relative "support/watch"
require_relative "fake_history"
require_relative "../lib/main/core"
require_relative "../lib/main/macos"
require_relative "nothing_unheard"

# Where a click in the bakery's window goes. No click is made: AppKit gives one to a table
# only in the app that has the front, which any other program can take.
class MacOSClicksTest < Minitest::Test
  APP = Step::NSApplication.shared_application

  def setup
    @clock = FakeClock.new(Time.now)
    APP.activation_policy = Step::NSApplicationActivationPolicyRegular
    history = Bakery::UndoHistory.new(press: Bakery::MacOS::Press.method(:now))
    @office = Bakery::MacOS::Office.new(Bakery::House.new(Bakery::Sample.records(clock: @clock), history:, presenters: Bakery::Presenters::Mac.new), history, Bakery::MacOS::Forgetful.new)
    Bakery::MacOS::Office.dress(APP)
    @office.set_up
    APP.finish_launching
    @office.main_window.window.order_front(nil)
  end

  def teardown
    @office.main_window.window.close
    @office.status_item.remove
  end

  def desk = @office.desk

  def room(name)
    @office.main_window.go_to(name)
    @office.main_window.window.content_view.layout_subtree_if_needed
    @office.main_window.room(name)
  end

  # What the block gives, once AppKit has laid it out.
  def once
    found = nil
    assert(Watch.await { Step.cf_run_loop_run_in_mode(Step::KCFRunLoopDefaultMode, 0.05, false) unless (found = yield); found })
    found
  end

  def meter(view) = view.is_a?(Step::NSLevelIndicator) ? view : view.subviews.to_a.filter_map { |below| meter(below) }.first

  # The views and the controllers that a click at a part of the way across a view goes to,
  # one after another, until one takes it.
  def takers(view, across)
    point = view.convert_point(Step::CGPoint[view.bounds.size.width * across, view.bounds.size.height / 2], to_view: nil)
    content = view.window.content_view
    first = content.hit_test(content.superview.convert_point(point, from_view: nil))
    Enumerator.produce(first) { |one| one.next_responder || raise(StopIteration) }.to_a
  end

  def test_a_click_on_the_meter_of_a_day_goes_to_the_day
    days = room("Week").days
    day = once { days.item_at_index_path(Step::NSIndexPath.index_path_for_item(2, in_section: 0)) }
    meter = meter(day.view)
    takers = takers(meter, 0.9)

    refute_includes takers, meter
    assert_equal [day, days], takers & [day, days]
  end

  def test_a_click_on_the_meter_of_a_shelf_goes_to_the_shelf
    table = room("Pantry").table
    # A small screen has no room for the last column.
    table.scroll_column_to_visible(4)
    meter = table.view_at_column(4, row: 3, make_if_necessary: true)
    takers = takers(meter, 0.9)

    refute_includes takers, meter
    assert_equal [table.row_view_at_row(3, make_if_necessary: false), table], takers & [table.row_view_at_row(3, make_if_necessary: false), table]
  end

  # Has AppKit take the events that wait, as an app that runs does.
  def take_events
    while (event = APP.next_event_matching_mask(Step::NSEventMaskAny, until_date: Step::NSDate.date_with_time_interval_since_now(0.1), in_mode: Step::NSDefaultRunLoopMode, dequeue: true))
      APP.send_event(event)
    end
  end

  # Presses the pointer in a view, takes it across the parts of the view's width, and lets go.
  def drag(view, *parts)
    window = view.window
    kinds = [Step::NSEventTypeLeftMouseDown, *[Step::NSEventTypeLeftMouseDragged] * (parts.size - 1), Step::NSEventTypeLeftMouseUp]
    kinds.zip([*parts, parts.last]) do |kind, part|
      place = view.convert_point(Step::CGPoint[view.bounds.size.width * part, view.bounds.size.height / 2], to_view: nil)
      APP.post_event(Step::NSEvent.mouse_event_with_type(kind, location: place, modifier_flags: 0, timestamp: Step::NSProcessInfo.process_info.system_uptime, window_number: window.window_number, context: nil, event_number: 0, click_count: 1, pressure: 1.0), at_start: false)
    end
    take_events
  end

  # The list of the orders that take an ingredient, once somebody has asked for it beside the shelf.
  def takers_beside(ingredient)
    pantry = room("Pantry")
    pantry.table.choose(Looking.at(@office.desk.house.pantry).shelves.find { |shelf| shelf.name == ingredient }.id)
    pantry.show_takers(nil)
    @office.takers.last.tap { |list| once { list.window&.visible? } }
  end

  # Drags the list off its shelf, as somebody does who presses the pointer above its rows. AppKit
  # goes by where the pointer is in one turn after another.
  def drag_off(list)
    window = list.window
    head = below(list.view).find { |view| view.is_a?(Step::NSTextField) && view.string_value == "Orders That Take It" }
    from = head.convert_point(Step::CGPoint[5, 5], to_view: nil)
    going = [Step::NSEventTypeLeftMouseDown, *[Step::NSEventTypeLeftMouseDragged] * 12, Step::NSEventTypeLeftMouseUp]
    going.each_with_index do |kind, step|
      place = Step::CGPoint[from.x + (step * 10), from.y - (step * 8)]
      APP.post_event(Step::NSEvent.mouse_event_with_type(kind, location: place, modifier_flags: 0, timestamp: Step::NSProcessInfo.process_info.system_uptime, window_number: window.window_number, context: nil, event_number: 0, click_count: 1, pressure: 1.0), at_start: false)
      take_events
    end
    once { list.kept? && list.window.parent_window.nil? }
    list
  end

  def customers(list) = Array.new(list.table.number_of_rows) { |row| list.table.view_at_column(0, row:, make_if_necessary: true).text_field.string_value }

  def test_a_list_that_somebody_drags_off_its_shelf_stays_whatever_they_do_in_the_office
    list = drag_off(takers_beside("Lemons"))
    window = list.window

    assert_equal ["Lemons", "Orders That Take Lemons", ["Imogen Vale", "Lucian Thorn"]], [list.title, window.accessibility_label, customers(list)]
    room("Orders")
    @office.main_window.window.miniaturize(nil)
    take_events
    @office.main_window.window.close
    take_events

    assert_predicate window, :visible?
    desk.house.form(Looking.at(desk.house.shelf, list.id).takers.first.id).first.name("Imogen Wren")

    assert_equal ["Imogen Wren", "Lucian Thorn"], customers(list)
    undo = Bakery::MacOS::Menus.plain("Undo", "undo:")
    commands = list.supplemental_target_for_action("undo:", sender: undo)

    assert commands.validate_menu_item(undo)
    assert_equal desk.history.manager.undo_menu_item_title, undo.title
    commands.undo(undo)

    assert_equal ["Imogen Vale", "Lucian Thorn"], customers(list)
    assert_same list, @office.takers_of(list.id)
    window.perform_close(nil)
    once { !window.visible? }

    assert_empty @office.takers
  end

  def test_two_lists_are_beside_each_other_and_one_that_is_there_comes_to_the_front
    lemons = drag_off(takers_beside("Lemons"))
    flour = drag_off(takers_beside("Flour"))

    assert_equal [true, true], [lemons, flour].map { |list| list.window.visible? }
    window = lemons.window
    room("Pantry").table.choose(lemons.id)
    room("Pantry").show_takers(nil)

    assert_equal [2, window], [@office.takers.size, lemons.window]
  ensure
    @office.takers.dup.each(&:close)
  end

  def test_a_list_goes_with_its_ingredient
    list = drag_off(takers_beside("Lemons"))
    window = list.window
    desk.house.instance_variable_get(:@records).write("Later", { ["ingredient", list.id] => { "here" => nil } })

    refute_predicate window, :visible?
    assert_empty @office.takers
  end

  # Closed by its button, and by the office.
  def test_a_list_is_as_good_as_the_first_time_however_often_somebody_asks_for_it
    lists = Array.new(6) do |round|
      elsewhere do
        list = drag_off(takers_beside("Lemons"))

        assert_equal ["Imogen Vale", "Lucian Thorn"], customers(list)
        round.even? ? list.window.perform_close(nil) : list.close
        once { @office.takers.empty? }
        Step::WeakRef.new(list)
      end
    end
    14.times do
      elsewhere { take_events }
      GC.start
    end

    assert_operator lists.count(&:weakref_alive?), :<=, 1
  end

  # Runs the block in a fiber, whose stack goes with it, so that nothing left there keeps a list.
  def elsewhere(&) = Fiber.new(&).resume

  # Has the block's steps done while an alert waits, one after another, each until it gives something.
  # Gives what the alert ended with.
  def while_waiting(alert, *steps)
    turns = 0
    timer = Step::NSTimer.timer_with_time_interval(0.05, repeats: true) do |_timer|
      steps.shift if steps.first&.call
      alert.window.perform_close(nil) || APP.stop_modal if (turns += 1) > 1200 || steps.empty?
    end
    Step::NSRunLoop.main_run_loop.add_timer(timer, for_mode: Step::NSRunLoopCommonModes)
    alert.run_modal

    assert_empty steps, "a step was never done"
  ensure
    timer&.invalidate
  end

  def press(window, characters, code, modifiers = 0)
    APP.post_event(Step::NSEvent.key_event_with_type(Step::NSEventTypeKeyDown, location: Step::CGPoint[0, 0], modifier_flags: modifiers, timestamp: Step::NSProcessInfo.process_info.system_uptime, window_number: window.window_number, context: nil, characters:, characters_ignoring_modifiers: characters, is_a_repeat: false, key_code: code), at_start: false)
  end

  def click(window, place)
    [Step::NSEventTypeLeftMouseDown, Step::NSEventTypeLeftMouseUp].each do |kind|
      APP.post_event(Step::NSEvent.mouse_event_with_type(kind, location: place, modifier_flags: 0, timestamp: Step::NSProcessInfo.process_info.system_uptime, window_number: window.window_number, context: nil, event_number: 0, click_count: 1, pressure: 1.0), at_start: false)
    end
  end

  # AppKit gives neither a key nor a click to another window meanwhile, but for a panel that says that it
  # takes them.
  def test_the_help_can_be_used_while_an_alert_waits_and_the_alert_goes_on_after_that
    help = Bakery::MacOS::HelpWindow.new(Bakery::Around.help(Bakery::MacOS.read_help), Bakery::MacOS::Forgetful.new)
    Bakery::MacOS::Office.dress(APP, help:)
    alert = Bakery::MacOS.alert("The bakery can’t open.", "Part of its file is damaged.", ["Quit"])
    help.offer(alert)
    APP.activate_ignoring_other_apps(true)
    page = -> { help.reader.page&.path unless help.reader.web.loading? || help.reader.web.hidden? }
    link = nil
    found = nil
    down = nil
    while_waiting(
      alert,
      # The Help menu goes on too.
      -> { APP.active? && press(alert.window, "?", 44, Step::NSEventModifierFlagCommand | Step::NSEventModifierFlagShift).then { true } },
      -> { help.reader? && page.call == "index.html" && help.panel.key_window? },
      -> { help.reader.web.evaluate_java_script("var r=document.querySelector('a').getBoundingClientRect();[r.left+r.width/2,r.top+r.height/2].join()") { |at, _| link = at.to_s.split(",").map(&:to_f) } || true },
      -> { link && help.reader.web.then { |web| click(help.panel, web.convert_point(Step::CGPoint[link.first, web.flipped? ? link.last : web.bounds.size.height - link.last], to_view: nil)) }.then { true } },
      -> { page.call == "tutorials/your-first-order.html" },
      -> { press(help.panel, " ", 49) || true },
      -> { help.reader.web.evaluate_java_script("scrollY") { |y, _| down = y } && false || down.to_i.positive? },
      -> { help.panel.make_first_responder(help.reader.search) && "shelf".each_char { |one| press(help.panel, one, 0) }.then { true } },
      -> { help.reader.results.chosen && (found = help.reader.search.string_value.to_s) == "shelf" },
      -> { help.panel.close || true },
      -> { alert.window.key_window? && alert.window.visible? }
    )

    assert_equal "shelf", found
    assert_equal "The bakery can’t open.", alert.message_text
  ensure
    help&.panel&.close
    APP.unregister_user_interface_item_search_handler(help) if help
  end

  def below(view) = [view, *view.subviews.to_a.flat_map { |one| below(one) }]

  # Has the color panel show its wheel, and speak to somebody without a window in front.
  def wheel_for(target)
    panel = Step::NSColorPanel.shared_color_panel
    panel.mode = Step::NSColorPanelModeWheel
    panel.set_target(target)
    panel.set_action(:"changeColor:")
    panel.order_front(nil)
    once { below(panel.content_view).find { |view| view.class.name.to_s.end_with?("ColorPickerWheelView") && view.bounds.size.width.positive? } }
  end

  def test_each_drag_through_the_color_panel_is_one_step_to_undo
    @office.open_window("sample-3")
    window = @office.order_windows.last
    window.form.tabs.selected_tab_view_item_index = 1
    field = once { below(window.window.content_view).find { |view| view.is_a?(Bakery::MacOS::MessageField) } }
    window.window.make_first_responder(field)
    editor = field.current_editor
    editor.selected_range = Step::NSRange[0, 5]
    take_events
    wheel = wheel_for(editor)
    color = -> { window.order.line.look.pieces.first.color&.then { |one| [one.red, one.green, one.blue] } }
    drag(wheel, 0.3, 0.4, 0.5, 0.6)
    first = color.call
    drag(wheel, 0.7, 0.8, 0.9)

    refute_equal [nil, first], [first, color.call]
    desk.history.manager.undo

    assert_equal first, color.call
    desk.history.manager.undo

    assert_nil color.call
    refute_predicate desk.history.manager, :can_undo?
  ensure
    Step::NSColorPanel.shared_color_panel.then { |panel| panel.set_target(nil) || panel.close }
    window&.window&.close
  end
end
