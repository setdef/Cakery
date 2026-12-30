# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "../apple/chosen_picture"

module Bakery
  module MacOS
    # A photo, which somebody can drop from the Finder.
    class PhotoWell < Step::NSImageView
      def self.dropping(&dropped) = new.tap { |well| well.set_up(dropped) }

      def set_up(dropped)
        @dropped = dropped
        register_for_dragged_types([Step::NSPasteboardTypeFileURL])
      end

      def dragging_entered(dragging) = enabled? && photo(dragging) ? Step::NSDragOperationCopy : Step::NSDragOperationNone

      def perform_drag_operation(dragging)
        @dropped.call(photo(dragging).path)
        true
      end

      private

      def photo(dragging)
        only_images = { Step::NSPasteboardURLReadingContentsConformToTypesKey => ["public.image"] }
        dragging.dragging_pasteboard.read_objects_for_classes([Step::NSURL], options: only_images).first_object
      end
    end

    # The photo of the order, and where another comes from: the library, a file, or a drop.
    # While one is on its way, it says how far that is, and offers to stop.
    class PhotoFields < Step::NSObject
      attr_reader :view

      # `subject` has the `form` to show, and `filling` to change it.
      def initialize(subject)
        super()
        @subject = subject
        @well = well
        @choose = chooser
        @remove = Build.button(Named[:orders, :remove], self, :remove_photo)
        @bar = bar
        @coming = Build.column(Build.note(Named[:orders, :getting_the_photo]), Build.row(@bar, Build.button(Named[:common, :stop], self, :stop_photo)), spacing: 4)
        @trouble = Build.explanation("", 190)
        @view = Build.column(Build.row(@well, Build.column(@choose, @remove)), @coming, @trouble, spacing: 6)
      end

      def show(form)
        editable = form&.editable || false
        photo = Looked.at(form && @subject.filling&.last&.fetch(:photo))
        [@choose, @remove].each { |control| control.enabled = editable }
        @well.enabled = editable
        @well.image = photo&.bytes&.then { |bytes| Step::NSImage.alloc.init_with_data(bytes) }
        @remove.hidden = !form&.photo
        show_coming(photo&.coming)
        @trouble.string_value = photo&.trouble.to_s
        @trouble.hidden = @trouble.string_value.empty?
      end

      # Takes a photo from a file, such as one that somebody drops from the Finder.
      def take(path)
        path && @subject.filling&.first&.bring_photo(ChosenPicture.file(path))
      end

      # Asks for a photo of the library, with the system's picker, in a sheet on the window.
      def choose_from_library(_sender)
        controller = @subject.filling&.first or return
        window = @view.window or return
        require_relative "../apple/photo_library"
        picker = PhotoLibrary.picker do |done, chosen|
          done.presenting_view_controller&.dismiss_view_controller(done)
          controller.bring_photo(chosen) if chosen
        end
        # A sheet is as small as the picker lets it be, which is too small to tell photos in.
        Step::NSLayoutConstraint.activate_constraints([picker.view.width_anchor.constraint_greater_than_or_equal_to_constant(760), picker.view.height_anchor.constraint_greater_than_or_equal_to_constant(520)])
        window.content_view_controller&.present_view_controller_as_sheet(picker)
      rescue LoadError
        ASK.call(Named[:orders, :this_mac_has_no_picker_for], Named[:orders, :choose_a_file_instead], Named[:common, :ok])
      end

      # Asks for a file, in a sheet on the window.
      def choose_file(_sender)
        controller = @subject.filling&.first or return
        window = @view.window or return
        panel = Step::NSOpenPanel.open_panel
        Step.framework("UniformTypeIdentifiers")
        panel.allowed_content_types = [Step::UTTypeImage]
        panel.message = Named[:orders, :choose_a_photo_of_a_cake]
        panel.begin_sheet_modal_for_window(window) do |response|
          panel.url&.path&.then { |path| controller.bring_photo(ChosenPicture.file(path)) } if response == Step::NSModalResponseOK
        end
      end

      def remove_photo(_sender) = @subject.filling&.first&.remove_photo
      def stop_photo(_sender) = @subject.filling&.first&.stop_photo

      private

      def well
        PhotoWell.dropping { |path| take(path) }.tap do |well|
          well.image_frame_style = Step::NSImageFrameGrayBezel
          well.editable = false
          well.accessibility_label = Named[:orders, :photo]
          Build.width(well, 96)
          Build.height(well, 72)
        end
      end

      # A pull-down button, whose first item is its title.
      def chooser
        Step::NSPopUpButton.alloc.init_with_frame(Step::CGRect[0, 0, 0, 0], pulls_down: true).tap do |button|
          button.add_item_with_title(Named[:orders, :choose])
          choices = PhotoChoices.new(self)
          { Named[:orders, :photos] => "chooseFromLibrary:", Named[:orders, :file] => "chooseFile:" }.each do |title, action|
            item = button.menu&.add_item_with_title(title, action:, key_equivalent: "")
            item&.target = choices
          end
          button.accessibility_label = Named[:orders, :choose_a_photo]
        end
      end

      def bar
        Step::NSProgressIndicator.new.tap do |bar|
          bar.indeterminate = false
          bar.accessibility_label = Named[:orders, :on_its_way]
          Build.width(bar, 120)
        end
      end

      def show_coming(chosen)
        @coming.hidden = chosen.nil?
        # An older macOS has a bar that can't watch a progress.
        @bar.observed_progress = chosen&.progress if @bar.respond_to?(:observed_progress=)
      end
    end

    # The target of what the menu of that button has. Nothing leads from a menu to the window that
    # it is in, so with the fields as the target, the window would stay once somebody has closed it.
    class PhotoChoices < Step::NSObject
      def initialize(fields)
        super()
        @fields = Step::WeakRef.new(fields)
      end

      def choose_from_library(sender) = @fields.choose_from_library(sender)
      def choose_file(sender) = @fields.choose_file(sender)
    end
  end
end
