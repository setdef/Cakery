# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

# What the app does with the system's picker of photos. The picker isn't presented, since it
# would show the photos of whoever is at the Mac.
require "minitest/autorun"
require_relative "../lib/screens/apple/photo_library"
require_relative "nothing_unheard"

class PhotoLibraryTest < Minitest::Test
  # A stand-in for what the picker gives of a photo that somebody chose.
  class Result < Step::NSObject
    attr_accessor :item_provider
  end

  def setup
    @done = []
    @picker = Bakery::PhotoLibrary.picker { |picker, chosen| @done << [picker, chosen] }
    # The picker has no more than a weak reference to what hears of it.
    GC.start
  end

  # The picker says what somebody chose to its delegate, with the photos that they chose.
  def choose(results) = @picker.delegate.picker(@picker, did_finish_picking: results)

  def test_it_shows_photos_and_nothing_else_one_at_a_time
    configuration = @picker.configuration

    assert_equal [1, Step::PHPickerConfigurationAssetRepresentationModeCompatible], [configuration.selection_limit, configuration.preferred_asset_representation_mode]
    assert_equal Step::PHPickerFilter.images_filter, configuration.filter
  end

  def test_the_photo_that_somebody_chooses_is_on_its_way
    choose(Step::NSArray.array_with_object(Result.new.tap { |result| result.item_provider = Step::NSItemProvider.new }))

    assert_equal @picker, @done.dig(0, 0)
    assert_instance_of Bakery::ChosenPicture, @done.dig(0, 1)
  end

  def test_whoever_chooses_none_brings_none
    choose(Step::NSArray.array)

    assert_equal [[@picker, nil]], @done
  end
end
