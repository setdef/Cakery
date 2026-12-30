# frozen_string_literal: true

# The pages of the help in the system's search, against one that stands in.
require "minitest/autorun"
require "json"
require "tmpdir"
require_relative "showpiece_parts"
require_relative "fake_history"
require_relative "fake_index"
require_relative "bakery_parts"
require_relative "order_parts"
require_relative "../lib/main/core"
require_relative "../lib/bakery/search/help_entries"

class SearchHelpTest < Minitest::Test
  PAGES = [
    { path: "index.html", title: "Cakery Help", summary: "", headings: "", text: "Count a shelf" },
    { path: "how-to/count-a-shelf.html", title: "Count a shelf", summary: "Bakery takes the ingredients off.", headings: "If it differs\nAn empty shelf", text: "Open the shelf." },
    { path: "reference/order.html", title: "An order", summary: "", headings: "Its bill", text: "Rush" }
  ].freeze

  def setup
    @place = Dir.mktmpdir
    @index = FakeIndex.new
    @record = FakeRecord.new
    begin_with(PAGES)
  end

  def teardown = FileUtils.remove_entry(@place)

  # The app as it starts, with a help that has these pages.
  def begin_with(pages)
    File.write(File.join(@place, "pages.json"), JSON.generate(pages))
    @search = Bakery::KeepSearch.new(@index, @record, Bakery::Presenters::ElsewherePresenter.new, help: Bakery::HelpEntries.new(Bakery::ReadHelp.new(@place), Bakery::Presenters::ElsewherePresenter.new))
  end

  def open(records = nil, domain: nil, domains: ["own"])
    @search.about(records, domain:, domains:)
    @index.run
  end

  def records
    clock = FakeClock.new(Time.new(2027, 3, 1, 9))
    BakeryParts.empty(clock:).tap do |records|
      BakeryParts.beginning(records).call
      draft = OrderParts.draft(records, history: FakeHistory.new)
      draft.change_customer(name: "Ansel Birch")
      draft.write_down
    end
  end

  def helped
    [].tap { |shown| @search.when_help_chosen { |path| shown << path } }
  end

  def test_the_pages_are_there_before_there_is_a_bakery
    open

    assert_equal ["An order", "Count a shelf"], @index.titles
    assert_equal ["help/page/how-to/count-a-shelf.html", "help/page/reference/order.html"], @index.items.keys.sort
  end

  def test_a_page_is_found_by_what_it_is_about_and_looks_unlike_an_order
    open
    page = @index.items.fetch("help/page/how-to/count-a-shelf.html").last

    assert_equal ["Help · Bakery takes the ingredients off.", ["Count a shelf", "If it differs", "An empty shelf"], nil], [page.text, page.words, page.cake]
    assert_equal "Help", @index.items.fetch("help/page/reference/order.html").last.text
  end

  def test_a_page_comes_after_whatever_the_bakery_has_of_the_same_words
    records = self.records
    ShowpieceParts.draft(records, history: FakeHistory.new).tap { |draft| draft.name = "Garden Party" }.write_down
    open(records, domain: "own")
    ranks = @index.items.values.map(&:last).group_by(&:kind).transform_values { |all| all.map { |one| one.rank.to_f } }
    pages = ranks.delete("page")

    assert_equal %w[customer idea order], ranks.keys.sort
    assert_operator pages.max, :<, ranks.values.flatten.min
  end

  def test_the_pages_stay_whichever_bakery_is_open_and_are_sent_once
    open(records, domain: "own")
    batches = @index.batches
    open(nil, domains: ["own"])
    open(records, domain: "theirs", domains: %w[own theirs])
    open(nil, domains: ["own"])

    assert_equal 2, @index.items.keys.count { |one| one.start_with?("help/") }
    # One batch for the other bakery, and none for the pages.
    assert_equal batches + 1, @index.batches
  end

  def test_after_an_update_a_page_has_its_new_words_or_is_gone
    open
    begin_with([PAGES.first, PAGES.last.merge(title: "An order, line by line")])
    open

    assert_equal ["An order, line by line"], @index.titles
  end

  def test_whoever_turns_the_search_off_finds_no_page
    open(records, domain: "own")
    @search.on = false
    @index.run

    assert_empty @index.items
    @search.on = true
    @index.run

    assert_includes @index.titles, "Count a shelf"
  end

  def test_an_app_without_a_help_leaves_no_page_behind
    open
    begin_with([])
    open

    assert_empty @index.items
  end

  def test_choosing_a_page_opens_it_though_there_is_no_bakery
    @search.choose("help/page/how-to/count-a-shelf.html")
    shown = helped
    @search.choose("help/page/reference/order.html")

    assert_equal ["how-to/count-a-shelf.html", "reference/order.html"], shown
  end

  def test_choosing_a_page_says_nothing_of_the_bakery_that_is_open
    open(records, domain: "own")
    said = []
    @search.when_missing { said << :missing }
    @search.when_chosen { |kind, _id| said << kind }
    shown = helped
    @search.choose("help/page/reference/order.html")

    assert_equal [["reference/order.html"], []], [shown, said]
  end

  def test_a_page_that_the_app_has_no_more_leads_to_the_contents
    controller, help = Bakery::Around.help(Bakery::ReadHelp.new(@place))
    opened = %w[reference/order.html how-to/gone.html].map do |path|
      controller.open(path)
      help.page.path
    end

    assert_equal ["reference/order.html", "index.html"], opened
  end
end
