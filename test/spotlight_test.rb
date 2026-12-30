# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

# How the bakery talks to Core Spotlight, against an index that stands in. No test here makes a
# CSSearchableIndex, so none puts anything into a search, or reads one.
require "minitest/autorun"
require_relative "../lib/main/core"
require_relative "../lib/bakery/search/search_entries"
require_relative "../lib/devices/spotlight"
require_relative "nothing_unheard"

class SpotlightTest < Minitest::Test
  # What the adapter asks of a CSSearchableIndex. It answers on another thread, as the system does.
  class Index
    attr_reader :log, :items
    attr_accessor :index_delegate, :state, :error

    def initialize
      @log = []
      @items = []
    end

    def begin_index_batch = log << :begin

    def index_searchable_items(items, completion_handler:)
      self.items.concat(items)
      log << [:index, items.size]
    end

    def delete_searchable_items_with_identifiers(gone, completion_handler:) = log << [:delete, gone]

    def end_index_batch_with_client_state(state, completion_handler:)
      self.state = state
      answer(completion_handler)
    end

    def delete_searchable_items_with_domain_identifiers(domains, completion_handler:)
      log << [:drop, domains]
      answer(completion_handler)
    end

    def delete_all_searchable_items_with_completion_handler(handler)
      log << :clear
      answer(handler)
    end

    def fetch_last_client_state_with_completion_handler(&)
      state = self.state
      error = self.error
      Thread.new { yield state, error }
    end

    private

    def answer(handler)
      error = self.error
      Thread.new { handler.call(error) }
    end
  end

  def setup
    @index = Index.new
    @png = Step::NSData.data_with_bytes("png", length: 3)
    @drawn = []
    @search = Bakery::Spotlight.new(@index, trial: Bakery::Trial.new) { |cake| (@drawn << cake) && @png }
  end

  # Turns the main run loop until the block gives something.
  def wait
    deadline = Time.now + 30
    until (found = yield)
      raise "nothing came" if Time.now > deadline

      Step::NSRunLoop.current_run_loop.run_until_date(Step::NSDate.date_with_time_interval_since_now(0.01))
    end
    found
  end

  def answer
    said = []
    yield ->(*words) { said << words }
    wait { said.first }
  end

  def entry(cake: Bakery::Telling.look(Bakery::Cake.new), rank: 27.0) = Bakery::SearchEntries::Entry.new("order", "a", "Ansel Birch", "Order 7", ["Ansel Birch", "7"], cake, rank)

  def test_an_item_says_what_the_entry_says_and_stays
    assert_equal [true], answer { |heard| @search.change([["own/order/a", "own", entry]], [], "token", &heard) }

    item = @index.items.first
    set = item.attribute_set

    assert_equal ["own/order/a", "own"], [item.unique_identifier.to_s, item.domain_identifier.to_s]
    assert_equal ["Ansel Birch", "Order 7", ["Ansel Birch", "7"], 27.0], [set.title.to_s, set.content_description.to_s, set.keywords.map(&:to_s), set.ranking_hint]
    assert_equal 3, set.thumbnail_data.length
    assert_operator item.expiration_date.time_interval_since_now, :>, 100 * 365 * 24 * 3600
    assert_equal [:begin, [:index, 1]], @index.log
  end

  def test_cakes_that_look_alike_are_drawn_once
    answer { |heard| @search.change([["1", "own", entry], ["2", "own", entry], ["3", "own", entry(cake: nil, rank: nil)]], [], "token", &heard) }

    assert_equal 1, @drawn.size
    assert_nil @index.items.last.attribute_set.thumbnail_data
    assert_nil @index.items.last.attribute_set.ranking_hint
  end

  def test_what_is_gone_is_taken_out_and_the_token_is_kept
    answer { |heard| @search.change([], ["own/order/a"], "token", &heard) }

    assert_equal [:begin, [:delete, ["own/order/a"]]], @index.log
    assert_equal ["token", true], answer { |heard| @search.token(&heard) }
  end

  def test_an_index_that_lost_it_has_no_token
    assert_equal [nil, true], answer { |heard| @search.token(&heard) }
  end

  def test_what_the_index_refuses_is_said
    @index.error = Step::NSError.error_with_domain("CSIndexErrorDomain", code: -1000, user_info: nil)

    assert_equal [false], answer { |heard| @search.drop(["own"], &heard) }
    assert_equal [false], answer { |heard| @search.clear(["own"], &heard) }
    assert_equal [nil, false], answer { |heard| @search.token(&heard) }
  end

  def test_the_search_asks_for_what_it_lost_again
    asked = []
    @search.when_lost { |identifiers, done| (asked << identifiers) && done.call }
    acknowledged = []
    delegate = @index.index_delegate
    delegate.searchable_index(nil, reindex_searchable_items_with_identifiers: ["own/order/a"], acknowledgement_handler: -> { acknowledged << :some })
    delegate.searchable_index(nil, reindex_all_searchable_items_with_acknowledgement_handler: -> { acknowledged << :all })
    wait { acknowledged.size == 2 }

    assert_equal [["own/order/a"], nil], asked
  end

  def test_a_trial_takes_out_its_own_bakeries_and_nothing_else
    @search = Bakery::Spotlight.new(@index, trial: Bakery::Trial.new("Tuesday")) { nil }
    answer { |heard| @search.change([["own/order/a", "own", entry(cake: nil)]], ["own/order/b"], "token", &heard) }
    item = @index.items.first

    assert_equal ["Tuesday-own/order/a", "Tuesday-own"], [item.unique_identifier.to_s, item.domain_identifier.to_s]
    assert_includes @index.log, [:delete, ["Tuesday-own/order/b"]]
    answer { |heard| @search.drop(["gone"], &heard) }
    answer { |heard| @search.clear(["own", "theirs"], &heard) }

    assert_equal [[:drop, ["Tuesday-gone"]], [:drop, ["Tuesday-own", "Tuesday-theirs"]]], @index.log.last(2)
    refute_includes @index.log, :clear
  end

  def test_a_trial_hears_only_of_its_own_results
    search = Bakery::Spotlight.new(@index, trial: Bakery::Trial.new("Tuesday")) { nil }
    asked = []
    search.when_lost { |identifiers, done| (asked << identifiers) && done.call }
    acknowledged = []
    @index.index_delegate.searchable_index(nil, reindex_searchable_items_with_identifiers: ["own/order/a", "Tuesday-own/order/b"], acknowledgement_handler: -> { acknowledged << true })
    wait { acknowledged.any? }

    assert_equal [["own/order/b"]], asked
    activity = Step::NSUserActivity.alloc.init_with_activity_type(Step::CSSearchableItemActionType)
    said = %w[Tuesday-own/order/b own/order/a].map do |identifier|
      activity.user_info = { Step::CSSearchableItemActivityIdentifier => identifier }
      search.own(search.read(activity).last)
    end

    assert_equal ["own/order/b", ""], said
  end

  def test_an_activity_of_the_system_s_says_what_somebody_did
    activity = lambda do |type, told|
      Step::NSUserActivity.alloc.init_with_activity_type(type).tap { |one| one.user_info = told }
    end

    assert_equal [:show, "own/order/a"], @search.read(activity.call(Step::CSSearchableItemActionType, { Step::CSSearchableItemActivityIdentifier => "own/order/a" }))
    assert_equal [:search, "Ansel"], @search.read(activity.call(Step::CSQueryContinuationActionType, { Step::CSSearchQueryString => "Ansel" }))
    assert_nil @search.read(activity.call("com.setdef.step.bakery.place", {}))
  end
end
