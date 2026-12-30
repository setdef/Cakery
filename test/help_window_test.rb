# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

# The help on a Mac, with the pages that the app has. Its window is made, and never shows.
require "minitest/autorun"
require "open3"
require "rbconfig"
require "tmpdir"
require_relative "../lib/main/core"
require_relative "../lib/main/macos"
require_relative "../lib/devices/spotlight"
require_relative "support/watch"
require_relative "fake_index"
require_relative "nothing_unheard"

class HelpWindowTest < Minitest::Test
  MacOS = Bakery::MacOS

  def setup
    @help = window_of(Bakery::Around.help(MacOS.read_help))
    MacOS::Office.dress(app, help: @help)
  end

  def teardown = app.unregister_user_interface_item_search_handler(@help)

  def app = Step::NSApplication.shared_application

  # A way to the help whose window only counts how often it would come to the front.
  def window_of(help, memory = @memory = MacOS::Forgetful.new)
    MacOS::HelpWindow.new(help, memory).tap do |way|
      shown = @shown = []
      way.define_singleton_method(:make_panel) { super().tap { |panel| panel.define_singleton_method(:make_key_and_order_front) { |_sender| shown << title.to_s } } }
    end
  end

  def without_pages = MacOS::HelpWindow.new(Bakery::Around.help(Bakery::ReadHelp.new(Dir.mktmpdir)), MacOS::Forgetful.new)
  # Once the window has something in it.
  def reader = once { @help.reader? }.then { @help.reader }
  def path = reader.page&.path
  def menu(title = "Help") = app.main_menu.item_with_title(title).submenu
  def item(action, menu = self.menu) = menu.item_array.to_a.find { |one| one.action == action }

  # Has AppKit send what a click sends.
  def click(control) = app.send_action(control.action, to: control.target, from: control)

  def once
    found = nil
    assert(Watch.await { Step.cf_run_loop_run_in_mode(Step::KCFRunLoopDefaultMode, 0.02, false) unless (found = yield); found })
    found
  end

  # Waits until a page shows.
  def at(path) = once { self.path == path && !reader.web.hidden? && !reader.web.loading? }
  def script(text) = [].then { |said| reader.web.evaluate_java_script(text) { |value, _error| said << value } && once { said.any? } && said.first }

  # Follows a link of the page, as a click does.
  def follow(href) = script("document.querySelector('a[href=\"#{href}\"]').click()||1")

  # What macOS hands the app for a result that somebody chose in the search of the Mac.
  def chosen(identifier)
    activity = Step::NSUserActivity.alloc.init_with_activity_type(Step::CSSearchableItemActionType)
    activity.user_info = { Step::CSSearchableItemActivityIdentifier => identifier }
    activity
  end

  # The bakery isn't open here at any time, as while the app asks how to begin one.
  def test_a_page_that_somebody_chose_in_the_search_opens_before_the_bakery_does
    index = FakeIndex.new
    bakery = Bakery::OpenBakery.new(nil, sample: nil, search: Bakery::KeepSearch.new(index, FakeRecord.new, Bakery::Presenters::ElsewherePresenter.new))
    safekeeping = MacOS::Safekeeping.new(Bakery::Opening.new(bakery, presenters: Bakery::Presenters::Mac.new), help: @help)
    delegate = MacOS::Opening.new(safekeeping, nil)

    assert delegate.application(app, continue_user_activity: chosen("help/page/reference/order.html"))
    assert_empty @shown
    safekeeping.listen_for_the_help
    at("reference/order.html")
    delegate.application(app, continue_user_activity: chosen("help/page/how-to/gone.html"))
    at("index.html")

    assert_equal 2, @shown.size
  end

  def test_the_help_menu_opens_the_contents_and_then_the_page_that_somebody_left
    refute_predicate @help, :reader?
    open = item("openHelp:")
    # The key works before anybody has had the menu open.
    assert_equal @help, open.target
    @help.menu_needs_update(menu)

    assert_equal ["Cakery Help", "?", @help.panel], [open.title.to_s, open.key_equivalent.to_s, open.target]
    click(open)
    at("index.html")

    assert_equal "Cakery Help", @help.panel.title
    follow("reference/order.html")
    at("reference/order.html")

    assert_equal "An order", @help.panel.title
    click(open)

    assert_equal ["reference/order.html", 2], [path, @shown.size]
    # Another day, of which the bakery's preferences alone are left.
    MacOS::Office.dress(app)
    @help = window_of(Bakery::Around.help(MacOS.read_help), @memory)
    MacOS::Office.dress(app, help: @help)
    @help.open
    at("reference/order.html")
  end

  def test_somebody_who_follows_a_link_can_go_back_and_forward_and_to_the_contents
    @help.open
    at("index.html")

    assert_equal [false, false], %w[goBack: goForward:].map { |action| @help.panel.validate_menu_item(item(action)) }
    follow("reference/order.html")
    at("reference/order.html")
    click(item("goBack:"))
    at("index.html")

    assert_equal [false, true], %w[goBack: goForward:].map { |action| @help.panel.validate_menu_item(item(action)) }
    click(item("goForward:"))
    at("reference/order.html")
    click(item("openContents:"))
    at("index.html")

    assert_equal(%w[Back Forward Contents], @help.panel.toolbar.items.to_a.flat_map { |one| one.is_a?(Step::NSToolbarItemGroup) ? one.subitems.to_a : [one] }.map { |one| one.label.to_s }.first(3))
  end

  def test_the_buttons_over_a_page_are_on_where_they_lead_somewhere
    @help.open
    at("index.html")
    on = lambda do
      buttons = @help.panel.toolbar.items.to_a.flat_map { |one| one.is_a?(Step::NSToolbarItemGroup) ? one.subitems.to_a : [one] }.first(3)
      buttons.each(&:validate).to_h { |button| [button.label.to_s, button.enabled?] }
    end

    assert_equal({ "Back" => false, "Forward" => false, "Contents" => true }, on.call)
  end

  def test_an_app_without_pages_offers_none
    help = without_pages
    MacOS::Office.dress(app, help:)
    alert = MacOS.alert("The bakery can’t open.", "", ["Quit"])
    help.offer(alert, :cant_open)

    assert_empty(menu.item_array.to_a.map { |item| item.title.to_s })
    assert_nil help.button(:cant_open)
    refute_predicate alert, :shows_help?
  end

  def test_an_alert_and_a_button_lead_to_the_page_about_them
    alert = MacOS.alert("The bakery can’t open.", "", ["Quit"])
    @help.offer(alert, :cant_open)
    alert.layout
    find(alert.window.content_view) { |button| button.bezel_style == Step::NSBezelStyleHelpButton }.then { |button| click(button) }
    at("how-to/open-a-bakery-that-cant-open.html")
    click(@help.button(:people))
    at("how-to/work-with-others-in-one-bakery.html")

    assert_predicate @help.panel, :works_when_modal
    assert_equal 2, @shown.size
  end

  # As AppKit does it, on a thread of its own.
  def test_the_search_of_the_menu_finds_a_page_and_opens_it
    found = nil
    Thread.new { @help.search_for_items_with_search_string("shelves", result_limit: 5, matched_item_handler: ->(items) { found = items }) }.join

    assert_equal "Put away a delivery, or count a shelf", @help.localized_titles_for_item(found.first).first
    @help.perform_action_for_item(found.first)
    at("how-to/put-away-a-delivery.html")
    @help.show_all_help_topics_for_search_string("shelves")

    assert_equal ["shelves", found.first, true], [reader.search.string_value, reader.results.chosen.path, reader.web.hidden?]
    @help.search_for_items_with_search_string("bakery", result_limit: 0, matched_item_handler: ->(items) { found = items })

    assert_empty found
  end

  def type(words)
    reader.search.string_value = words
    reader.control_text_did_change(nil)
  end

  def press(key) = reader.control(reader.search, text_view: nil, do_command_by_selector: key)

  def test_the_pages_change_under_the_search_as_somebody_types
    @help.open
    at("index.html")
    type("aller")

    assert_operator reader.results.number_of_rows, :>, 1
    assert_predicate reader.web, :hidden?
    type("zebra")

    assert_predicate reader.results, :hidden?
    assert find_text(@help.panel.content_view, "Nothing About “zebra”")
    press("cancelOperation:")

    assert_equal ["", false, "index.html"], [reader.search.string_value, reader.web.hidden?, path]
    type("allergens")
    likeliest = reader.results.chosen.path
    press("insertNewline:")
    at(likeliest)

    assert_equal "", reader.search.string_value
  end

  def test_the_letters_get_larger_and_smaller_and_stay_so
    @help.open
    at("index.html")
    3.times { @help.panel.zoom_in(nil) }

    assert_in_delta 1.5, reader.web.page_zoom
    assert_in_delta 1.5, @memory["help size"]
    20.times { @help.panel.zoom_in(nil) }

    refute @help.panel.validate_menu_item(item("zoomIn:", menu("View")))
    @help.panel.zoom_to_fit(nil)
    20.times { @help.panel.zoom_out(nil) }

    assert_in_delta 0.75, reader.web.page_zoom
    refute @help.panel.validate_menu_item(item("zoomOut:", menu("View")))
  end

  def test_words_are_found_on_the_page
    @help.open
    at("index.html")

    refute @help.panel.validate_menu_item(item("findNext:", menu("Edit").item_with_title("Find").submenu))
    @help.panel.find_orders(nil)
    bar = reader.find_bar

    refute_predicate bar.view, :hidden?
    said = []
    bar.define_singleton_method(:say) { |found| super(found).tap { said << note.string_value.to_s } }
    %w[zebra Allergens].each do |words|
      bar.field.string_value = words
      bar.control_text_did_change(nil)
      once { said.any? { |one| one.empty? == (words != "zebra") } }
    end
    @help.panel.find_next(nil)
    once { said.size == 3 }

    assert_equal ["Not found", "", ""], said
    bar.control(bar.field, text_view: nil, do_command_by_selector: "cancelOperation:")

    assert_predicate bar.view, :hidden?
  end

  # Two commands of the menu bar are for something else while the help is in front.
  def test_the_menus_say_what_a_key_does_in_the_help
    edit = menu("Edit").item_with_title("Find").submenu
    titles = -> { [[edit, "findOrders:"], [menu("View"), "zoomToFit:"]].map { |menu, action| @help.menu_needs_update(menu).then { item(action, menu).title.to_s } } }

    assert_equal ["Find Orders…", "Zoom to Fit"], titles.call
    @help.panel.define_singleton_method(:key_window?) { true }

    assert_equal ["Find in Page…", "Actual Size"], titles.call
    @help.panel.define_singleton_method(:key_window?) { false }

    assert_equal ["Find Orders…", "Zoom to Fit"], titles.call
  end

  # What somebody's browser would open.
  class Outside
    attr_reader :urls

    def initialize = @urls = []
    def open_url(url) = urls << url.absolute_string.to_s
  end

  def test_a_link_out_of_the_help_opens_elsewhere_and_nothing_else_reaches_the_network
    @help.open
    at("index.html")
    reader.outside = Outside.new
    script("document.body.insertAdjacentHTML('beforeend', '<a href=\"https://example.com/a\">a</a><a href=\"file:///etc/hosts\">b</a>')||1")
    follow("https://example.com/a")
    once { reader.outside.urls.any? }
    follow("file:///etc/hosts")
    script("location.href='https://example.com/b';1")
    5.times { Step.cf_run_loop_run_in_mode(Step::KCFRunLoopDefaultMode, 0.05, false) }

    assert_equal [["https://example.com/a"], "index.html"], [reader.outside.urls, path]
  end

  # It takes a while, and nobody who opens the bakery would wait for it.
  def test_webkit_is_loaded_only_once_somebody_opens_the_help
    script = <<~RUBY
      require "main/core"
      require "main/macos"
      app = Step::NSApplication.shared_application
      help = Bakery::MacOS.help(Bakery::MacOS::Forgetful.new)
      Bakery::MacOS::Office.dress(app, help:)
      there = -> { !Step.ns_class_from_string("WKWebView").nil? }
      before = there.call
      raise "a window that nobody asked for" if help.instance_variable_get(:@panel)
      help.reader
      puts [help.there?, before, there.call].inspect
    RUBY
    said, = Open3.capture2e(RbConfig.ruby, "-I", File.expand_path("../lib", __dir__), "-e", script)

    assert_equal "[true, false, true]", said.lines.last.to_s.chomp
  end

  # What the app asks as it can't open leads to the page about that.
  def test_the_question_of_a_bakery_that_can_not_open_leads_there
    asked = []
    question = Bakery::ViewModels::Question.new("The bakery can’t open.", "", %i[again], :cant_open)
    ask = ->(title, _text, *_buttons, help: nil) { (asked << [title, help]) && 0 }
    controller = Object.new.tap { |one| one.define_singleton_method(:fault) { |_error| nil } }
    opening = Struct.new(:door).new([controller, Bakery::ViewModels::Opening.new(question:)])
    [@help, without_pages, nil].each { |help| MacOS::Safekeeping.new(opening, ask:, help:).give_up(StandardError.new) }
    alert = MacOS.alert("", "", ["Quit"])
    asked.first.last.call(alert)

    assert_equal "how-to/open-a-bakery-that-cant-open.html", alert.help_anchor.to_s
    assert_equal [nil, nil], asked.drop(1).map(&:last)
  end

  private

  def find(view, &) = view.is_a?(Step::NSButton) && yield(view) ? view : view.subviews.to_a.lazy.filter_map { |below| find(below, &) }.first
  def find_text(view, text) = (view.is_a?(Step::NSTextField) && view.string_value == text) || view.subviews.to_a.any? { |below| find_text(below, text) }
end
