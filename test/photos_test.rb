# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

# A photo that somebody chose and that has yet to arrive, with no screen and no Step.
require "minitest/autorun"
require_relative "filled_in"
require_relative "fake_history"
require_relative "held_to_signatures"
require_relative "../lib/main/core"

HeldToSignatures.watch(Bakery::ViewModels)

class PhotosTest < Minitest::Test
  # What a screen hands in for a picture that somebody chose, which arrives when the test says so.
  class Chosen
    attr_reader :stops

    def initialize = @stops = 0
    def bring(&arrived) = @arrived = arrived
    def started? = !@arrived.nil?
    def arrive(bytes = "a picture", trouble = nil) = @arrived.call(bytes, trouble)
    def stop = @stops += 1
  end

  def setup
    @clock = FakeClock.new(Time.new(2027, 3, 1, 9))
    @records = Bakery::Sample.records(Date.new(2027, 3, 1), clock: @clock)
    @history = FakeHistory.new
    @house = Bakery::House.new(@records, history: @history, presenters: Bakery::Presenters::Mac.new)
    @id = @records.orders.all.find { |order| order.photo.nil? && !order.canceled }.id
    @chosen = Chosen.new
    @heard = []
    @house.watch { |what| @heard << what }
  end

  def form = FilledIn.new(@house.form(@id))
  def draft = @draft ||= FilledIn.new(@house.draft).tap { |draft| draft.name = "Ansel Birch" }

  def test_a_photo_goes_to_its_order_once_it_arrives
    form.bring_photo(@chosen)

    assert_equal [@chosen, false], [form.part(:photo).coming, form.photo]
    @chosen.arrive

    assert_equal [nil, "a picture", nil], [form.part(:photo).coming, form.part(:photo).bytes, form.part(:photo).trouble]
    assert_equal ["Change of Photo"], @history.acts.map(&:first)
  end

  def test_whoever_shows_the_order_hears_that_one_is_on_its_way_and_that_it_could_not_come
    form.bring_photo(@chosen)
    @chosen.arrive(nil, :not_loaded)

    assert_equal %i[photo photo], @heard
    assert_equal ["The photo couldn’t be added. It couldn’t be loaded. A photo that is in iCloud takes a network.", nil, false], [form.part(:photo).trouble, form.part(:photo).coming, form.photo]
  end

  def test_whoever_hears_of_it_can_ask_the_source_how_far_it_is
    started = []
    @house.watch { |_what| started << @chosen.started? }
    form.bring_photo(@chosen)

    assert_equal [true], started
  end

  def test_an_order_keeps_the_photo_that_it_had_when_another_does_not_come
    form.bring_photo(@chosen)
    @chosen.arrive
    other = Chosen.new
    form.bring_photo(other)
    other.arrive(nil, :not_a_picture)

    assert_equal ["a picture", "The photo couldn’t be added. It isn’t a picture that the bakery can read."], [form.part(:photo).bytes, form.part(:photo).trouble]
  end

  def test_a_fault_as_it_is_kept_leaves_none_on_its_way
    @records.photos.define_singleton_method(:put) { |_bytes| raise IOError, "closed stream" }
    form.bring_photo(@chosen)

    assert_raises(IOError) { @chosen.arrive }
    assert_equal [nil, "The photo couldn’t be added. The bakery couldn’t keep it.", %i[photo photo]], [form.part(:photo).coming, form.part(:photo).trouble, @heard]
  end

  def test_a_fault_as_it_is_asked_for_leaves_none_on_its_way
    @chosen.define_singleton_method(:bring) { raise IOError, "gone" }

    assert_raises(IOError) { form.bring_photo(@chosen) }
    assert_equal [nil, "The photo couldn’t be added. The bakery couldn’t keep it."], [form.part(:photo).coming, form.part(:photo).trouble]
  end

  def test_one_that_somebody_stops_never_arrives
    form.bring_photo(@chosen)
    form.stop_photo
    @chosen.arrive

    assert_equal [1, nil, false], [@chosen.stops, form.part(:photo).coming, form.photo]
  end

  def test_the_last_one_that_somebody_chose_is_the_one
    form.bring_photo(@chosen)
    later = Chosen.new
    form.bring_photo(later)
    later.arrive("the later one")
    @chosen.arrive("the earlier one")

    assert_equal [1, "the later one", nil], [@chosen.stops, form.part(:photo).bytes, form.part(:photo).trouble]
  end

  def test_taking_the_photo_off_stops_one_on_its_way
    form.bring_photo(@chosen)
    form.remove_photo

    assert_equal [1, nil], [@chosen.stops, form.part(:photo).coming]
  end

  def test_one_for_an_order_that_somebody_canceled_meanwhile_is_not_put_on_it
    form.bring_photo(@chosen)
    @house.order(@id).first.cancel
    @chosen.arrive

    assert_equal ["The photo couldn’t be added. It was canceled.", false], [form.part(:photo).trouble, form.photo]
  end

  def test_nobody_is_done_with_a_draft_while_its_photo_is_on_its_way
    draft.bring_photo(@chosen)

    assert_equal [false, "Waiting for the photo", true], [draft.complete, draft.lacks, draft.changed]
    @chosen.arrive

    assert_equal [true, "", "a picture"], [draft.complete, draft.lacks, draft.part(:photo).bytes]
    assert_equal "a picture", FilledIn.new(@house.form(draft.write_down)).part(:photo).bytes
  end

  def test_whoever_watches_a_draft_hears_of_its_photo
    steps = 0
    draft.watch { steps += 1 }
    draft.bring_photo(@chosen)
    @chosen.arrive(nil, :not_a_picture)

    assert_equal [2, "The photo couldn’t be added. It isn’t a picture that the bakery can read."], [steps, draft.part(:photo).trouble]
  end

  def test_two_drafts_each_have_their_own
    other = FilledIn.new(@house.draft)
    draft.bring_photo(@chosen)

    assert_nil other.part(:photo).coming
    assert_nil form.part(:photo).coming
  end

  def test_all_that_are_on_their_way_can_be_left_at_once
    photos = Bakery::PhotosOnTheWay.new
    @house = Bakery::House.new(@records, history: @history, photos:, presenters: Bakery::Presenters::Mac.new)
    form.bring_photo(@chosen)
    other = Chosen.new
    draft.bring_photo(other)
    photos.stop_all
    @chosen.arrive

    assert_equal [1, 1, false], [@chosen.stops, other.stops, form.photo]
  end
end
