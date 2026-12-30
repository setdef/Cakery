# frozen_string_literal: true

# How the sharing stands, what an owner can do about it, and the words for that, without a file or iCloud.
require "minitest/autorun"
require_relative "bakery_parts"
require_relative "../lib/main/core"

class ShareBakeryTest < Minitest::Test
  Presenter = Bakery::Presenters::ICloudSharingPresenter

  # Stands as a test says, and answers when it says so.
  class FakeSharing
    attr_accessor :kind, :shared
    attr_reader :answer, :told

    def initialize = @told = []
    def standing = Bakery::Sharing::Standing.new(kind:, waiting: 3, stuck: 1, orders: 12)
    def start(&answer) = @answer = answer
    def shared? = shared
    def guest? = false
    def go_ahead = told << :go_ahead
    def look_again(at_once: false, &done) = told << done
    def arrive = told.grep(Proc).each(&:call)
  end

  def setup
    @records = BakeryParts.empty
    @sharing = FakeSharing.new
    @share = BakeryParts.share(@records, @sharing)
    @asked = []
  end

  def start = @share.start { |question| @asked << question }
  def news(kind) = (@sharing.kind = kind) && @share.news
  def words(kind) = Presenter.new.present(news(kind))

  def test_there_is_news_for_every_way_that_it_can_stand
    source = File.read(File.expand_path("../lib/storage/sharing.rb", __dir__))
    kinds = source[/def kind$.*?# Reads the whole/m].scan(/:(\w+)/).flatten.map(&:to_sym) | %i[disk broken full old]

    assert_equal kinds.sort, Bakery::ShareBakery::KINDS.sort
    assert_equal kinds.sort, Presenter::WORDS.keys.sort
    kinds.each { |kind| refute_match(/%|<|iCloud Kit|CloudKit|record|sync/i, words(kind).to_h.values_at(:title, :text).join) }
  end

  # A list that somebody pulled down stops as what is there arrives.
  def test_whoever_asks_for_what_is_new_hears_nothing_once_it_is_here
    heard = []
    @sharing.kind = :shared
    give_up = @share.ask_for_news { |news| heard << news }

    assert_empty heard
    @sharing.arrive
    give_up.call

    assert_equal [nil], heard
  end

  def test_whoever_asks_for_what_is_new_hears_why_it_is_not_here
    heard = []
    @sharing.kind = :nobody
    @share.ask_for_news { |news| heard << news.kind }
    @sharing.arrive

    assert_equal [:nobody], heard
  end

  # iCloud doesn't have to answer.
  def test_whoever_asks_for_what_is_new_hears_after_a_while_whatever_icloud_does
    heard = []
    @sharing.kind = :shared
    give_up = @share.ask_for_news { |news| heard << news.kind }
    give_up.call
    @sharing.arrive

    assert_equal [:unreachable], heard
  end

  def test_whoever_gave_up_on_a_bakery_that_is_still_arriving_hears_that
    heard = []
    @sharing.kind = :arriving
    @share.ask_for_news { |news| heard << news.kind }.call

    assert_equal [:arriving], heard
  end

  def test_only_an_app_that_can_share_can_be_asked_for_what_is_new
    assert_predicate @share, :shares?
    refute_predicate BakeryParts.share(@records, nil), :shares?
  end

  def test_the_news_says_how_much
    assert_equal "12 orders so far.", words(:arriving).text
    BakeryParts.beginning(@records).call

    assert_equal "12 orders so far. You can take another one meanwhile.", words(:arriving).text
    assert_match(/\A3 changes are kept here/, words(:leaving).text)
    assert_match(/\A1 change is too large/, words(:stuck).text)
  end

  def test_only_what_waits_for_somebody_is_urgent_and_only_a_choice_has_a_button
    refute_predicate news(:leaving), :urgent
    refute_predicate news(:nobody), :urgent
    assert_predicate news(:full), :urgent
    assert_equal ["Put Them Together", nil], [words(:apart).button, words(:shared).button]
    @share.go_ahead

    assert_equal [:go_ahead], @sharing.told
  end

  def test_whoever_is_at_work_sees_only_what_matters_there
    assert_equal [:arriving, nil, :disk], %i[arriving shared disk].map { |kind| news(kind) && @share.headline&.kind }
    refute_predicate @share, :arriving?
  end

  # What every bakery begins with comes from there, but for what its owner has taken away.
  def test_a_new_device_takes_over_the_bakery_that_there_is_and_adds_nothing
    start
    @sharing.answer.call(true)

    assert_equal [nil], @asked
    assert_empty @records.changes.to_a
  end

  def test_a_new_owner_chooses_how_to_begin
    start

    assert_empty @asked
    @sharing.answer.call(false)

    assert_equal [:new], @asked
    assert BakeryParts.beginning(@records).new?
  end

  def test_nobody_waits_long_for_icloud_and_nobody_is_asked_twice
    start
    @share.stop_looking
    @sharing.answer.call(true)

    assert_equal [:unsure], @asked
    assert_includes Presenter.new.beginning(:unsure), "yours comes here later"
    refute_includes Presenter.new.beginning(:new), "yours comes here later"
  end

  def test_a_bakery_that_has_begun_is_asked_nothing
    BakeryParts.beginning(@records).call
    start

    assert_equal [nil], @asked
    @sharing.answer.call(false)

    assert_equal [nil], @asked
  end

  # A screen that shows as the bakery opens has the news on it.
  def test_there_is_news_once_the_bakery_can_be_shown
    BakeryParts.beginning(@records).call
    begun = []
    @sharing.define_singleton_method(:start) { |&_answer| begun << :sharing }
    @share.start { begun << :shown }

    assert_equal %i[sharing shown], begun
  end

  def test_an_app_that_can_not_share_is_whole_and_says_nothing_of_it
    @share = BakeryParts.share(@records, nil)
    start

    assert_equal [:new], @asked
    assert_nil @share.news
    refute_predicate @share, :comes_back?
    assert_nil @share.look_again
  end

  def test_whoever_brings_back_a_copy_hears_what_comes_back_with_it
    refute_predicate @share, :comes_back?
    @sharing.shared = true

    assert_predicate @share, :comes_back?
    assert_includes Presenter.new.what_comes_back, "iCloud"
  end
end
