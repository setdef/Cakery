# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "kit"

module Bakery
  module IOS
    # Tells whoever is at work in the app that a cake is done, or that somebody comes soon, at the top
    # of whichever screen they are on. The screens make room for it, so it covers nothing, and it leaves
    # the keyboard and any sheet as they are. One is there at a time, and the next comes once somebody
    # has seen to it.
    class DueBanner
      # As wide as a hand, also on an iPad.
      WIDEST = 480.0
      # How much of what the keyboard leaves it may take. In large text, the rest of it scrolls.
      MOST = 0.4
      # As high as the usual text takes sideways, in points, and what a bar and a field take below it.
      LEAST = 64.0
      BELOW = 110.0

      def initialize(counter) = @counter = counter

      def let_go
        take_away
        @due = @counter = nil
      end

      # Shows what there is to tell now, over all else, or goes.
      def show
        tabs = @counter&.tabs
        return unless tabs&.view&.window

        window = @counter.help&.front_window || tabs.view.window
        before = @due
        @due = due
        return keep_in_front(window) if @due == before && @surface

        take_away
        return unless @due

        @surface = Surface.for(@due, @counter)
        @surface.put_on(window)
        say unless before&.id == @due.id
      end

      # Shows it anew, as after somebody turned the iPhone or chose another size of text.
      def show_again
        show if take_away
      end

      private

      # What to tell first, a ViewModels::Due, or nil.
      def due
        controller, reminders = @counter.house.reminders
        controller.look_at_due
        reminders.due.first
      end

      # A sheet that came since has to make room too.
      def keep_in_front(window)
        window.bring_subview_to_front(@surface)
        @surface.set_needs_layout
      end

      def take_away
        surface = @surface or return
        @surface = nil
        surface.go
      end

      # It can be felt, and heard by somebody who can't see it. An order's menu has the same answers.
      def say
        C::UINotificationFeedbackGenerator.new.notification_occurred(C::UINotificationFeedbackTypeWarning)
        C.ui_accessibility_post_notification(C::UIAccessibilityAnnouncementNotification, "#{@due.title}. #{@due.text}")
      end

      # What shows: the text, whose tap leads to the order, the answers, and a cross that puts it away.
      class Surface < C::UIView
        def self.for(due, counter)
          new.tap do |surface|
            surface.background_color = C::UIColor.secondary_system_background_color
            surface.layer.corner_radius = 20.0
            surface.layer.border_width = 0.5
            surface.layer.border_color = C::UIColor.separator_color.cg_color
            low = low?(counter)
            # Beside a keyboard there, a line of larger text would be cut off.
            surface.maximum_content_size_category = C::UIContentSizeCategoryAccessibilityLarge if low
            surface.fill(parts(due, counter, low), low ? 8.0 : 12.0)
          end
        end

        # Whether somebody holds an iPhone sideways.
        def self.low?(counter) = counter.tabs.trait_collection.vertical_size_class == C::UIUserInterfaceSizeClassCompact

        # Made here, since UIKit keeps the blocks of the buttons, which would hold the surface.
        def self.parts(due, counter, low)
          reminders = counter.house.reminders.first
          large = Kit.large_text?(counter.tabs)
          answers = buttons(due, reminders, large:)
          # Beside each other, their words stay on one line, and those of the order wrap.
          answers.each { |button| button.set_content_compression_resistance_priority(C::UILayoutPriorityRequired, for_axis: C::UILayoutConstraintAxisHorizontal) } unless large
          said = Kit.stack([about(due, counter), *(Kit.stack(answers, axis: large ? C::UILayoutConstraintAxisVertical : C::UILayoutConstraintAxisHorizontal) if answers.any?)], axis: low && !large ? C::UILayoutConstraintAxisHorizontal : C::UILayoutConstraintAxisVertical)
          cross = button(nil, C::UIButtonConfiguration.plain_button_configuration, "xmark", &closing(reminders, due.id))
          cross.accessibility_label = Named[:staff, :close]
          # It would take a third of the width that the words need.
          cross.maximum_content_size_category = C::UIContentSizeCategoryExtraExtraExtraLarge
          cross.set_content_hugging_priority(C::UILayoutPriorityRequired, for_axis: C::UILayoutConstraintAxisHorizontal)
          cross.set_content_compression_resistance_priority(C::UILayoutPriorityRequired, for_axis: C::UILayoutConstraintAxisHorizontal)
          Kit.stack([said, cross], axis: C::UILayoutConstraintAxisHorizontal, alignment: C::UIStackViewAlignmentTop)
        end

        # A tap on what it says leads to the order.
        def self.about(due, counter)
          look = C::UIButtonConfiguration.plain_button_configuration
          look.subtitle = due.text
          look.title_alignment = C::UIButtonConfigurationTitleAlignmentLeading
          look.base_foreground_color = C::UIColor.label_color
          look.content_insets = C::NSDirectionalEdgeInsets[4.0, 0.0, 4.0, 4.0]
          button(due.title, look) do
            counter.house.reminders.first.put_away(due.id)
            counter.keeping&.show_order(due.order)
          end.tap { |about| about.content_horizontal_alignment = C::UIControlContentHorizontalAlignmentLeading }
        end

        # Made here, where no button is, since UIKit has each block as long as its button.
        def self.closing(reminders, id) = ->(_action) { reminders.put_away(id) }
        def self.answering(reminders, id, answer) = ->(_action) { reminders.say(id, answer) }

        # The first answer has a button, and the others share one.
        def self.buttons(due, reminders, large:)
          first, *others = due.answers.map { |answer, title| Kit.action(title, &answering(reminders, due.id, answer)) }
          return [] unless first

          looks = [C::UIButtonConfiguration.filled_button_configuration, C::UIButtonConfiguration.gray_button_configuration]
          looks.each { |look| look.title_line_break_mode = C::NSLineBreakByTruncatingTail } unless large
          looks.last.title = due.more
          more = C::UIButton.button_with_configuration(looks.last, primary_action: nil)
          more.menu = Kit.menu("", others)
          more.shows_menu_as_primary_action = true
          [C::UIButton.button_with_configuration(looks.first, primary_action: first), more]
        end

        def self.button(title, look, symbol = nil, &)
          look.title = title
          look.image = Kit.symbol(symbol) if symbol
          C::UIButton.button_with_configuration(look, primary_action: Kit.action("", &).tap { |action| action.title = title.to_s })
        end

        def fill(content, margin)
          @scroll = C::UIScrollView.new
          Kit.fill(self, @scroll, margin:)
          Kit.fill(@scroll, content, @scroll.content_layout_guide)
          fits = @scroll.height_anchor.constraint_equal_to_anchor(content.height_anchor)
          fits.priority = 700.0
          C::NSLayoutConstraint.activate_constraints([content.width_anchor.constraint_equal_to_anchor(@scroll.frame_layout_guide.width_anchor), fits])
        end

        def put_on(window)
          @over = window
          self.translates_autoresizing_mask_into_constraints = false
          window.add_subview(self)
          safe = window.safe_area_layout_guide
          wide = width_anchor.constraint_equal_to_constant(WIDEST)
          wide.priority = 750.0
          C::NSLayoutConstraint.activate_constraints([
            @highest = height_anchor.constraint_less_than_or_equal_to_constant(0.0), wide, width_anchor.constraint_less_than_or_equal_to_anchor(safe.width_anchor, constant: -16.0),
            center_x_anchor.constraint_equal_to_anchor(safe.center_x_anchor), top_anchor.constraint_equal_to_anchor(safe.top_anchor, constant: 4.0)
          ])
          keyboard_moved(nil)
          C::NSNotificationCenter.default_center.add_observer(self, selector: :keyboard_moved, name: C::UIKeyboardDidChangeFrameNotification, object: nil)
          # Shows whether there is more to scroll to, in large text.
          C.on_main_async { @scroll.flash_scroll_indicators }
        end

        # It is as high as fits above the keyboard. With a constraint to the keyboard's guide, UIKit
        # would lay out the screens for this, and this for the screens, over and over.
        def keyboard_moved(_notification)
          window = self.window or return
          keyboard = screens.first.view.keyboard_layout_guide.layout_frame.origin.y
          # UIKit hasn't laid out a guide that is at the top.
          keyboard = window.bounds.size.height if keyboard < 1.0
          highest = [(keyboard - window.safe_area_insets.top) * MOST, LEAST].max
          @room = keyboard
          @highest.constant = highest if (@highest.constant - highest).abs > 1.0
        end

        def layout_subviews
          super
          keyboard_moved(nil)
          make_room
        end

        def go
          C::NSNotificationCenter.default_center.remove_observer(self)
          remove_from_superview
          screens.each { |screen| push_down(screen, 0.0) }
          @over = nil
        end

        private

        # What the window shows, such as the tabs, and each sheet over that.
        def screens
          screens = [@over.root_view_controller]
          screens << screens.last.presented_view_controller while screens.last.presented_view_controller
          screens
        end

        # Each screen begins below this, as far as this is over it. Sideways, a keyboard leaves too little
        # for that. This then covers the bar of a sheet, and not what somebody types.
        def make_room
          window = self.window or return
          bottom = frame.origin.y + frame.size.height + 4.0
          bottom = 0.0 if @room.to_f - bottom < BELOW
          changed = screens.map do |screen|
            next if screen.is_a?(C::UIAlertController)

            top = screen.view.convert_point(C::CGPoint[0.0, 0.0], to_view: window).y
            push_down(screen, [bottom - top - (screen.view.safe_area_insets.top - screen.additional_safe_area_insets.top), 0.0].max)
          end
          show_what_somebody_types(screens.last.view) if changed.any?
        end

        # Whether that is another room than before.
        def push_down(screen, points)
          return false if (screen.additional_safe_area_insets.top - points).abs < 1.0

          screen.additional_safe_area_insets = C::UIEdgeInsets[points, 0.0, 0.0, 0.0]
          true
        end

        def show_what_somebody_types(view)
          view.layout_if_needed
          typed = first_responder_in(view) or return
          list = typed.superview
          list = list.superview until list.nil? || list.is_a?(C::UITableView) || list.is_a?(C::UICollectionView)
          list&.scroll_rect_to_visible(typed.convert_rect(typed.bounds, to_view: list), animated: false)
        end

        def first_responder_in(view) = view.first_responder? ? view : view.subviews.to_a.lazy.filter_map { |below| first_responder_in(below) }.first
      end
    end
  end
end
