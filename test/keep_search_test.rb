# frozen_string_literal: true

# What keeps the system's search in step with the bakery, against one that stands in.
require "minitest/autorun"
require "json"
require_relative "fake_history"
require_relative "fake_index"
require_relative "bakery_parts"
require_relative "order_parts"
require_relative "../lib/main/core"
require_relative "../lib/bakery/search/keep_search"

class KeepSearchTest < Minitest::Test
  DATE = Date.new(2027, 3, 1)

  def setup
    @clock = FakeClock.new(Time.new(2027, 3, 1, 9))
    @records = records
    @history = FakeHistory.new
    @index = FakeIndex.new
    @record = FakeRecord.new
    @search = Bakery::KeepSearch.new(@index, @record, Bakery::Presenters::ElsewherePresenter.new)
    take("Ansel Birch")
  end

  def records = BakeryParts.empty(clock: @clock).tap { |records| BakeryParts.beginning(records).call }

  def take(name, into = @records)
    draft = OrderParts.draft(into, history: @history || FakeHistory.new)
    draft.change_customer(name:)
    draft.change(pickup: Time.new(2027, 3, 5, 12))
    OnRecord.order(into, draft.write_down)
  end

  def open(records = @records, domain: "own", domains: ["own"])
    @search.about(records, domain:, domains:)
    @index.run
  end

  def test_what_there_is_goes_in_once_the_bakery_is_open
    open

    assert_equal ["Ansel Birch", "Ansel Birch"], @index.titles
    assert_equal ["own", "own"], @index.items.values.map(&:first)
    assert(@index.items.keys.all? { |identifier| identifier.start_with?("own/") })
  end

  def test_years_of_orders_are_compared_over_many_turns_too
    600.times { |number| @records.write("New", { ["customer", "c#{number}"] => { "here" => true, "name" => "Customer #{number}" } }) }
    open
    @search = Bakery::KeepSearch.new(@index, @record, Bakery::Presenters::ElsewherePresenter.new)
    @search.about(@records, domain: "own", domains: ["own"])
    turns = 0
    turns += @index.turn while @index.turns.positive?

    assert_operator turns, :>, 60
  end

  def test_a_result_is_drawn_anew_when_the_message_looks_otherwise
    edit = OrderParts::OneOrder.new(@records, @records.orders.all.first.id, history: @history)
    edit.change_cake(message: "Farewell")
    open
    before = @index.items.fetch("own/order/#{edit.id}").last
    edit.change_cake(lettering: Bakery::Lettering.of([["Farewell", { "size" => 2.0 }]], "Farewell"))
    @index.run

    refute_equal before.cake, @index.items.fetch("own/order/#{edit.id}").last.cake
  end

  def test_only_what_the_record_never_had_waits_for_the_drive
    open
    durable = @record.durable
    OrderParts::OneOrder.new(@records, @records.orders.all.first.id, history: @history).change_customer(name: "Ansel Beech")
    @index.run

    assert_equal durable, @record.durable
  end

  def test_nothing_goes_there_that_the_record_couldn_t_take
    @record.full = true
    open

    assert_empty @index.items
    @record.full = false
    @search.settle
    @index.run

    assert_equal 2, @index.items.size
  end

  def test_a_record_of_mostly_what_no_longer_holds_is_written_anew
    open
    600.times { @record.append([["off", false]], durable: false) }
    assert Bakery::KeepSearch.new(@index, @record, Bakery::Presenters::ElsewherePresenter.new).on?

    assert_operator @record.steps.size, :<, 10
  end

  def test_a_record_that_can_t_be_read_has_all_of_it_made_anew
    open
    @record.damage
    @search = Bakery::KeepSearch.new(@index, @record, Bakery::Presenters::ElsewherePresenter.new)
    batches = @index.batches
    open

    assert_operator @index.batches, :>, batches
    assert_equal 2, @index.items.size
  end

  def test_the_record_has_no_words_of_anybody_s
    open

    refute_includes JSON.generate(@record.steps), "Ansel"
    refute_includes JSON.generate(@record.steps), "Vanilla"
  end

  def test_opening_again_sends_nothing
    open
    batches = @index.batches
    @search = Bakery::KeepSearch.new(@index, @record, Bakery::Presenters::ElsewherePresenter.new)
    open

    assert_equal batches, @index.batches
  end

  def test_years_of_orders_go_in_over_many_turns
    60.times { |number| take("Customer #{number}") }
    @search.about(@records, domain: "own", domains: ["own"])
    assert_empty @index.items

    @index.run

    assert_equal 122, @index.items.size
    assert_operator @index.batches, :>, 3
  end

  def test_a_change_is_there_and_nothing_else_is_sent_again
    open
    order = @records.orders.all.first
    OrderParts::OneOrder.new(@records, order.id, history: @history).change_customer(name: "Ansel Beech")
    @index.run

    assert_equal ["Ansel Beech", "Ansel Beech"], @index.titles
  end

  def test_what_is_undone_is_gone
    open
    @history.undo
    @index.run

    assert_empty @index.items
  end

  def test_what_went_while_the_app_was_closed_is_gone_at_the_next_opening
    open
    @search = Bakery::KeepSearch.new(@index, @record, Bakery::Presenters::ElsewherePresenter.new)
    @history.undo
    open

    assert_empty @index.items
  end

  def test_the_switch_takes_all_of_it_away_and_stays_off
    open
    @search.on = false
    @index.run

    refute @search.on?
    assert_empty @index.items
    @search = Bakery::KeepSearch.new(@index, @record, Bakery::Presenters::ElsewherePresenter.new)
    open
    take("Nobody Hears")
    @index.run

    assert_empty @index.items
    @search.on = true
    @index.run

    assert_equal 4, @index.items.size
  end

  def test_taking_all_out_says_which_bakeries_are_the_app_s
    open(@records, domains: ["own", "theirs"])
    @search.on = false
    @index.run

    assert_equal ["own", "theirs"], @index.cleared.sort
  end

  def test_what_the_device_lost_comes_back_at_the_next_opening
    open
    @index.lose
    @search = Bakery::KeepSearch.new(@index, @record, Bakery::Presenters::ElsewherePresenter.new)
    open

    assert_equal 2, @index.items.size
  end

  def test_what_the_device_asks_for_again_is_sent_again
    open
    identifier = @index.items.keys.first
    @index.items.delete(identifier)
    acknowledged = false
    @index.ask_again([identifier]) { acknowledged = true }
    @index.run

    assert acknowledged
    assert_equal 2, @index.items.size
    @index.lose
    @index.ask_again(nil)
    @index.run

    assert_equal 2, @index.items.size
  end

  def test_what_is_refused_is_tried_at_the_next_look
    @index.refuses = [:change]
    open

    assert_empty @index.items
    @index.refuses = []
    @search.settle
    @index.run

    assert_equal 2, @index.items.size
  end

  def test_an_index_that_can_t_be_asked_is_left_alone
    open
    @index.refuses = [:token]
    @search = Bakery::KeepSearch.new(@index, @record, Bakery::Presenters::ElsewherePresenter.new)
    open

    assert_equal 2, @index.items.size
  end

  def test_each_bakery_stays_while_the_device_has_it
    open
    other = records
    take("Berenice Vale", other)
    open(other, domain: "theirs", domains: ["own", "theirs"])

    assert_equal ["Ansel Birch", "Ansel Birch", "Berenice Vale", "Berenice Vale"], @index.titles
    open(@records, domains: ["own"])

    assert_equal ["Ansel Birch", "Ansel Birch"], @index.titles
  end

  def test_a_bakery_that_the_device_no_longer_has_goes_though_none_is_open
    other = records
    take("Berenice Vale", other)
    open(other, domain: "theirs", domains: ["own", "theirs"])
    open(nil, domain: nil, domains: ["own"])

    assert_empty @index.items
  end

  # The app comes to the front before it has opened the bakery, as after an update, when it says first
  # that this takes a while.
  def test_nothing_goes_before_the_app_has_said_which_bakeries_there_are
    open
    @search = Bakery::KeepSearch.new(@index, @record, Bakery::Presenters::ElsewherePresenter.new)
    heard = false
    @search.settle { heard = true }
    @index.run

    assert_equal [2, true], [@index.items.size, heard]
    open

    assert_equal 2, @index.items.size
  end

  def test_who_waits_hears_once_the_work_is_done
    heard = []
    @search.about(@records, domain: "own", domains: ["own"])
    @search.settle { heard << @index.items.size }
    @index.run
    @search.settle { heard << :again }
    @index.run

    assert_equal [2, :again], heard
  end

  def chosen
    shown = []
    @search.when_missing { shown << :missing }
    @search.when_chosen { |kind, id| shown << [kind, id] }
    shown
  end

  def test_choosing_a_result_shows_it_once_there_is_a_screen
    open
    identifier, = @index.items.find { |key, _| key.include?("/order/") }
    @search = Bakery::KeepSearch.new(@index, @record, Bakery::Presenters::ElsewherePresenter.new)
    @search.choose(identifier)
    open

    assert_equal [["order", identifier.split("/").last]], chosen
  end

  def test_a_result_of_what_is_not_in_the_open_bakery_says_so
    open
    shown = chosen
    identifier = @index.items.keys.first
    @search.choose(identifier.sub("own/", "theirs/"))
    @history.undo
    @search.choose(identifier)

    assert_equal %i[missing missing], shown
  end

  def test_a_search_goes_on_in_the_app_once_there_is_a_screen
    said = []
    @search.look_for("Ansel")
    open
    @search.when_searched { |words| said << words }

    assert_equal ["Ansel"], said
  end

  def test_an_app_that_can_t_have_any_says_so
    search = Bakery::KeepSearch.new(nil, @record)
    search.about(@records, domain: "own", domains: ["own"])
    search.on = false

    refute search.possible?
    assert_equal 0, @record.writes
  end
end
