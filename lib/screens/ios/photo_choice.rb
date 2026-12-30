# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "kit"
require_relative "../apple/chosen_picture"

module Bakery
  module IOS
    # Where a photo for an order comes from: the library, the camera, or a file that a customer
    # sent.
    class PhotoChoice < C::NSObject
      adopt :UIImagePickerControllerDelegate, :UINavigationControllerDelegate, :UIDocumentPickerDelegate

      # The block gets the ChosenPicture, which has yet to bring its bytes.
      def initialize(&chosen)
        super()
        @chosen = chosen
      end

      # What a button offers, with `others` after that. `screen` gives the screen to show the
      # library, the camera, or the files over.
      def menu(screen, *others)
        Kit.menu("", [from_library(screen), *(from_camera(screen) if C::UIImagePickerController.source_type_available?(C::UIImagePickerControllerSourceTypeCamera)), from_files(screen), *others])
      end

      def from_library(screen) = Kit.action(Named[:orders, :photo_library], "photo.on.rectangle") { library(screen.call) }
      def from_camera(screen) = Kit.action(Named[:orders, :take_photo], "camera") { camera(screen.call) }
      def from_files(screen) = Kit.action(Named[:orders, :choose_file], "folder") { files(screen.call) }

      def image_picker_controller(camera, did_finish_picking_media_with_info:)
        image = did_finish_picking_media_with_info[C::UIImagePickerControllerOriginalImage]
        @chosen.call(ChosenPicture.encoded { C.ui_image_jpeg_representation(image, 0.95) }) if image
        camera.dismiss_view_controller_animated(true, completion: nil)
      end

      def document_picker(_files, did_pick_documents_at_ur_ls:)
        @chosen.call(ChosenPicture.file(did_pick_documents_at_ur_ls.first_object.path))
      end

      private

      def library(screen)
        require_relative "../apple/photo_library"
        picker = PhotoLibrary.picker do |done, chosen|
          done.dismiss_view_controller_animated(true, completion: nil)
          @chosen.call(chosen) if chosen
        end
        screen.present_view_controller(picker, animated: true, completion: nil)
      rescue LoadError
        Kit.tell(screen, Named[:orders, :there_is_no_picker_for_photos], Named[:orders, :take_a_photo_or_choose_a])
      end

      def camera(screen)
        camera = C::UIImagePickerController.new
        camera.source_type = C::UIImagePickerControllerSourceTypeCamera
        camera.delegate = self
        screen.present_view_controller(camera, animated: true, completion: nil)
      end

      def files(screen)
        files = C::UIDocumentPickerViewController.alloc.init_for_opening_content_types([C::UTType.type_with_identifier("public.image")], as_copy: true)
        files.delegate = self
        screen.present_view_controller(files, animated: true, completion: nil)
      end
    end
  end
end
