# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "chosen_picture"

Step.framework("PhotosUI")

module Bakery
  # The system's picker of the photos in somebody's library. It runs apart from the app, which
  # gets the photo that somebody chooses there and sees no other, so nobody is asked for leave.
  class PhotoLibrary < Step::NSObject
    adopt :PHPickerViewControllerDelegate

    # A picker to present. The block gets it once somebody is done with it, to take it away,
    # with the ChosenPicture, or nil when they chose none.
    def self.picker(&chosen) = new(chosen).picker_controller

    def initialize(chosen)
      super()
      @chosen = chosen
    end

    def picker_controller
      configuration = Step::PHPickerConfiguration.new
      configuration.filter = Step::PHPickerFilter.images_filter
      # A format that the system then makes of a photo whose own the app may not know.
      configuration.preferred_asset_representation_mode = Step::PHPickerConfigurationAssetRepresentationModeCompatible
      Step::PHPickerViewController.alloc.init_with_configuration(configuration).tap { |picker| picker.delegate = self }
    end

    def picker(picker, did_finish_picking:)
      result = did_finish_picking.first_object
      @chosen.call(picker, result && ChosenPicture.new(result.item_provider))
    end
  end
end
