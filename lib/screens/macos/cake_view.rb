# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # The cake of the selected order. Somebody can type the message on it, and drop a
    # color from the color panel on it.
    class CakeView < CakePortrait
      INCH = 24

      def self.showing(subject) = new.tap { |view| view.set_up(subject) }

      def set_up(subject)
        @subject = subject
        @typed = nil
        @indicator = Step::NSTextInsertionIndicator.new
        @indicator.display_mode = Step::NSTextInsertionIndicatorDisplayModeHidden
        add_subview(@indicator)
        register_for_dragged_types([Step::NSPasteboardTypeColor])
        subject.watch { |what| show if what == :orders }
        show
      end

      # One that was canceled, or that somebody may only look at, takes no message.
      def accepts_first_responder = !cake.nil? && @subject.form&.editable == true
      def mouse_down(_event) = accepts_first_responder && window&.make_first_responder(self)

      def become_first_responder
        type(cake.message)
        super
      end

      # What somebody typed goes into the order once they are done.
      def resign_first_responder
        typed = @typed
        type(nil)
        @subject.filling&.first&.message(typed) if typed
        super
      end

      def key_down(event) = interpret_key_events([event])
      def insert_text(text) = type("#{@typed}#{text}")
      def delete_backward(_sender) = type(@typed.to_s.chop)
      def insert_newline(_sender) = window&.make_first_responder(nil)

      # Leaves the message as it was.
      def cancel_operation(_sender)
        type(nil)
        window&.make_first_responder(nil)
      end

      def dragging_entered(_dragging) = accepts_first_responder ? Step::NSDragOperationCopy : Step::NSDragOperationNone

      def perform_drag_operation(dragging)
        color = Step::NSColor.color_from_pasteboard(dragging.dragging_pasteboard) or return false
        @subject.filling&.first&.icing(Build.amounts(color))
        true
      end

      # Shows all of the cake, with some room around it.
      def fit
        scroll = enclosing_scroll_view or return
        room = scroll.content_view.frame.size
        magnify([room.width / frame.size.width, room.height / frame.size.height].min * 0.94) if room.height.positive?
      end

      def zoom(factor) = magnify(enclosing_scroll_view.magnification * factor)

      private

      # The view is as large as the cake, so that the rulers measure it. The cake fits its
      # window again when it has other tiers.
      def show
        before = cake&.tiers
        self.cake = @subject.form&.look
        self.accessibility_role = accepts_first_responder ? Step::NSAccessibilityTextFieldRole : Step::NSAccessibilityImageRole
        self.accessibility_help = accepts_first_responder ? Named[:cakes, :type_the_message_on_the_cake] : ""
        return if cake.nil? || cake.tiers == before

        drawn = DrawnCake.of(cake)
        self.frame_size = Step::CGSize[drawn.width * INCH, drawn.height * INCH]
        fit
      end

      def letters
        typed = @typed&.then { |text| saying(text) }
        typed ? LETTERS.fitting(typed, drawing) : super
      end

      # The cake with a message that somebody is still typing.
      def saying(text)
        controller, form = @subject.filling
        controller&.look_saying(text)
        form&.saying
      end

      # Around the middle of what shows.
      def magnify(magnification)
        shown = enclosing_scroll_view.document_visible_rect
        middle = Step::CGPoint[shown.origin.x + (shown.size.width / 2), shown.origin.y + (shown.size.height / 2)]
        enclosing_scroll_view.set_magnification(magnification, centered_at_point: middle)
      end

      # The line at the end of what somebody types.
      def type(text)
        @typed = text
        self.needs_display = true
        @indicator.display_mode = text ? Step::NSTextInsertionIndicatorDisplayModeAutomatic : Step::NSTextInsertionIndicatorDisplayModeHidden
        return unless text

        origin = letters_origin
        size = letters.size
        @indicator.frame = Step::CGRect[origin.x + size.width + 1, origin.y, 2, size.height]
      end
    end

    # Keeps the cake in the middle, and all of it in view as the window changes its size.
    class Centered < Step::NSClipView
      def set_frame_size(size)
        super
        document_view&.fit
      end

      def constrain_bounds_rect(proposed)
        room = super
        document = document_view&.frame or return room
        room.origin.x = (document.size.width - room.size.width) / 2 if room.size.width > document.size.width
        room.origin.y = (document.size.height - room.size.height) / 2 if room.size.height > document.size.height
        room
      end
    end

    # The cake with rulers around it, whose unit is an inch of cake.
    module CakeScroll
      UNIT = "Cake Inches"

      # A split view with the cake, and a form beside it that somebody can hide. `foot` stays
      # under the form.
      def self.beside(cake, form, foot: nil)
        stage = Step::NSViewController.new
        stage.view = Build.fill(Step::NSView.new, around(cake))
        large = Step::NSSplitViewItem.split_view_item_with_view_controller(stage)
        large.minimum_thickness = 320
        about = Inspector.item(form)
        if foot
          bar = Step::NSSplitViewItemAccessoryViewController.new
          bar.view = Build.fill(Step::NSView.alloc.init_with_frame(Step::CGRect[0, 0, 300, 50]), foot, margin: 12)
          about.add_bottom_aligned_accessory_view_controller(bar)
          about.can_collapse = false
        end
        Step::NSSplitViewController.new.tap { |split| [large, about].each { |item| split.add_split_view_item(item) } }
      end

      def self.around(cake)
        Step::NSRulerView.register_unit_with_name(UNIT, abbreviation: "in", unit_to_points_conversion_factor: CakeView::INCH, step_up_cycle: [2.0], step_down_cycle: [0.5])
        Step::NSScrollView.new.tap do |scroll|
          scroll.content_view = Centered.new
          scroll.document_view = cake
          scroll.has_vertical_scroller = true
          scroll.has_horizontal_scroller = true
          scroll.autohides_scrollers = true
          scroll.allows_magnification = true
          scroll.min_magnification = 0.2
          scroll.max_magnification = 4.0
          scroll.has_horizontal_ruler = true
          scroll.has_vertical_ruler = true
          scroll.rulers_visible = true
          [scroll.horizontal_ruler_view, scroll.vertical_ruler_view].compact.each { |ruler| ruler.measurement_units = UNIT }
        end
      end
    end
  end
end
