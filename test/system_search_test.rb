# frozen_string_literal: true

# What the app says to the system's search as bakeries come and go, and what a screen gets of it,
# with a search that stands in.
require "minitest/autorun"
require "json"
require "tmpdir"
require_relative "opened"
require_relative "filled_in"
require_relative "looking"
require_relative "fake_history"
require_relative "fake_index"
require_relative "held_to_signatures"
require_relative "order_parts"
require_relative "../lib/main/core"

HeldToSignatures.watch(Bakery::ViewModels)

class SystemSearchTest < Minitest::Test
  def setup
    @place = Dir.mktmpdir
    @index = FakeIndex.new
    @search = Bakery::KeepSearch.new(@index, Bakery::SearchRecord.new(@place), Bakery::Presenters::ElsewherePresenter.new)
    @bakeries = Bakery::Bakeries.new(@place) { nil }
    @open = Bakery::OpenBakery.new(@bakeries.keeper, sample: Bakery::Sample.method(:visit), bakeries: @bakeries, search: @search)
    @opening = Opened.new(Bakery::Opening.new(@open, presenters: Bakery::Presenters::Mac.new))
  end

  def teardown
    @open.keeper.close
    FileUtils.remove_entry(@place)
  end

  def open
    assert_nil @opening.open
    @index.run
  end

  def take(name)
    draft = OrderParts.draft(@open.records, history: FakeHistory.new)
    draft.change_customer(name:)
    draft.write_down
    @index.run
  end

  def begin_with_an_order(name)
    open
    @opening.begin_with(:begin_empty)
    take(name)
  end

  def in_the_search = @index.items.values.map { |domain, entry| [domain, entry.title] }.uniq.sort

  def test_what_is_entered_in_the_open_bakery_is_found
    begin_with_an_order("Ansel Birch")

    assert_equal [["own", "Ansel Birch"]], in_the_search
    assert_path_exists File.join(@place, Bakery::SearchRecord::NAME)
  end

  def test_a_bakery_of_another_s_that_somebody_left_is_gone_from_the_search
    begin_with_an_order("Ansel Birch")
    id = @bakeries.join(Bakery::Membership.new(owner: "ada", zone: "bakery", me: "wren", may_change: true, name: "Ada's"))
    @open.go_to(id)
    open
    @opening.begin_with(:begin_empty)
    take("Berenice Vale")

    assert_equal [["own", "Ansel Birch"], [id, "Berenice Vale"]], in_the_search.sort_by(&:last)
    @open.go_to(nil)
    open

    assert_equal 2, in_the_search.size
    @bakeries.leave(id)
    open

    assert_equal [["own", "Ansel Birch"]], in_the_search
  end

  def test_a_screen_shows_the_switch_and_what_a_result_is_of
    begin_with_an_order("Ansel Birch")
    search = FilledIn.new(@opening.house(FakeHistory.new) { nil }.search)
    shown = []
    search.when_missing { shown << search.miss(true).then { search.not_here.title } }
    search.when_chosen { |kind, _id| shown << kind }
    search.when_searched { |words| shown << words }
    search.choose(@index.items.keys.find { |identifier| identifier.include?("/order/") })
    search.choose("elsewhere/order/gone")
    search.look_for("Ansel")

    assert_equal ["order", "That Isn’t Here", "Ansel"], shown
    assert_equal [true, true, nil, "Show in Search"], [search.possible, search.on, search.why_not, search.title]
    search.on = false
    done = false
    search.settle { done = true }
    @index.run

    assert_equal [false, true, []], [search.on, done, in_the_search]
    refute_empty search.about
    assert_includes search.miss(true).then { search.not_here.text }, "your bakeries"
  end

  def test_an_app_that_can_t_have_anything_found_says_so
    search = Looking.at(Bakery::Around.search(Bakery::KeepSearch.new))

    assert_equal [false, false], [search.possible, search.on]
    assert_equal "This copy of Cakery can’t show anything in the search of this device. Ask whoever set it up for one that can. The search in Cakery finds all of it.", search.why_not
  end
end
