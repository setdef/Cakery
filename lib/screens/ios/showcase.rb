# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "cake_view"

module Bakery
  module IOS
    # One cake at a time on the whole screen, for a customer to look at and swipe through.
    class Showcase < C::UIPageViewController
      adopt :UIPageViewControllerDataSource, :UIPageViewControllerDelegate

      # How much lower than over a page's foot the cake stands on an iPhone held sideways, where the
      # glass is beside it and every point of height counts.
      LOWER = 24

      attr_accessor :cakes, :screen

      # `screen` is the Cakes, which has what somebody can do with one.
      def self.for(cakes, at, screen)
        shown = alloc.init_with_transition_style(C::UIPageViewControllerTransitionStyleScroll, navigation_orientation: C::UIPageViewControllerNavigationOrientationHorizontal, options: nil)
        shown.cakes = cakes
        shown.screen = screen
        shown.turn_to(at)
        shown
      end

      def view_did_load
        super
        self.data_source = self
        self.delegate = self
        navigation_item.right_bar_button_item = C::UIBarButtonItem.alloc.init_with_bar_button_system_item(C::UIBarButtonSystemItemClose, target: self, action: :close)
        navigation_item.left_bar_button_item = @more = C::UIBarButtonItem.alloc.init_with_image(Kit.symbol("ellipsis"), style: C::UIBarButtonItemStylePlain, target: nil, action: nil)
        @more.accessibility_label = Named[:cakes, :more]
        @more.enabled = screen.counter.at_work.may_change
        like = C::UIBarButtonItem.alloc.init_with_title(Named[:cakes, :order_one_like_this], style: C::UIBarButtonItemStyleProminent, target: self, action: :order_one)
        like.enabled = screen.counter.at_work.may_change
        self.toolbar_items = [Kit.space, like, Kit.space]
        navigation_controller.toolbar_hidden = false
        add_panel
        tell_of_it
        register_for_trait_changes([C::UITraitVerticalSizeClass, C::UITraitPreferredContentSizeCategory], with_action: :lay_out_again)
      end

      def lay_out_again = view.set_needs_layout

      # UIKit keeps the items of a toolbar that goes with its screen, and all that it made for them, some
      # 50 KB each time (iOS 27.2.1), in a program in Objective-C alone too. So the items go first, under a
      # picture of the whole screen, which nobody can tell from it as it goes. One of the bar alone lacks
      # what is on its glass.
      def view_will_disappear(animated)
        super
        return unless navigation_controller&.being_dismissed?

        whole = navigation_controller.view
        picture = whole.snapshot_view_after_screen_updates(false)
        whole.add_subview(picture) if picture
        self.toolbar_items = nil
      end

      # The cake keeps clear of the glass, however large the words make that: above it, and beside it
      # on an iPhone held sideways, which has no height to spare.
      def view_did_layout_subviews
        super
        place_glass
        @pages&.each_value { |page| make_room(page) }
      end

      def turn_to(at)
        forward = C::UIPageViewControllerNavigationDirectionForward
        set_view_controllers([page(at)], direction: forward, animated: false, completion: nil)
      end

      def at = view_controllers.first_object.at
      def close(_sender) = dismiss_view_controller_animated(true, completion: nil)
      def order_one(_sender) = screen.order_one_like(cakes.fetch(at))

      # What is before and after a page, or nil at an end.
      def page_view_controller(_pages, view_controller_before_view_controller: nil, view_controller_after_view_controller: nil, did_finish_animating: nil,
                               previous_view_controllers: nil, transition_completed: nil)
        return turned_to(at) unless did_finish_animating.nil?

        next_at = view_controller_before_view_controller ? view_controller_before_view_controller.at - 1 : view_controller_after_view_controller.at + 1
        page(next_at) if (0...cakes.size).cover?(next_at)
      end

      def turned(dots)
        turn_to(dots.current_page)
        tell_of_it
      end

      private

      def turned_to(at)
        @dots.current_page = at
        tell_of_it
      end

      # The menu and the words on the glass are about the cake that shows.
      def tell_of_it
        cake = cakes.fetch(at)
        @more.menu = Kit.menu("", screen.changes(cake))
        @name.text = cake.name
        @size.text = cake.size
        view.set_needs_layout
      end

      def sideways? = trait_collection.vertical_size_class == C::UIUserInterfaceSizeClassCompact

      def make_room(page)
        size = @glass.frame.size
        page.keep_clear(*(sideways? ? [-LOWER, size.width + 32] : [size.height + 16, 0]))
      end

      # UIKit can ask for a page before anybody turns to it, and no property of its tells
      # of that page, so this holds each.
      def page(at) = (@pages ||= {})[at] ||= CakePage.for(cakes, at, screen.counter.house.scenery).tap { |page| make_room(page) if @glass }

      # What a customer who is handed the device reads: what the cake is called, its size, and which
      # of the cakes it is, on glass that floats over the counter.
      def add_panel
        @name = centered(Kit.label("", C::UIFontTextStyleHeadline))
        # In the color of the name, since a customer reads it through glass. The name is first by its size.
        @size = centered(Kit.label("", C::UIFontTextStyleSubheadline))
        words = Kit.stack([@name, @size, dots], spacing: 4.0)
        @glass = C::UIVisualEffectView.alloc.init_with_effect(C::UIGlassEffect.effect_with_style(C::UIGlassEffectStyleRegular))
        @glass.corner_configuration = C::UICornerConfiguration.configuration_with_uniform_radius(C::UICornerRadius.fixed_radius(26.0))
        Kit.fill(@glass.content_view, words, margin: 12.0)
        float(@glass)
      end

      def centered(label) = label.tap { label.text_alignment = C::NSTextAlignmentCenter }

      # Somebody can tap beside a dot for the next cake.
      def dots
        @dots = C::UIPageControl.new
        @dots.number_of_pages = cakes.size
        @dots.current_page = at
        # UIKit's are white, and so is the page in light mode.
        @dots.current_page_indicator_tint_color = C::UIColor.label_color
        @dots.page_indicator_tint_color = C::UIColor.tertiary_label_color
        @dots.add_target(self, action: :turned, for_control_events: C::UIControlEventValueChanged)
        @dots
      end

      # As wide as its words take, at the foot in the middle, or at the side.
      def float(glass)
        glass.translates_autoresizing_mask_into_constraints = false
        view.add_subview(glass)
        safe = view.safe_area_layout_guide
        @upright = [
          glass.center_x_anchor.constraint_equal_to_anchor(safe.center_x_anchor),
          glass.leading_anchor.constraint_greater_than_or_equal_to_anchor(safe.leading_anchor, constant: 16.0),
          glass.trailing_anchor.constraint_less_than_or_equal_to_anchor(safe.trailing_anchor, constant: -16.0),
          glass.bottom_anchor.constraint_equal_to_anchor(safe.bottom_anchor, constant: -8.0)
        ]
        @lying = [
          glass.center_y_anchor.constraint_equal_to_anchor(safe.center_y_anchor),
          glass.trailing_anchor.constraint_equal_to_anchor(safe.trailing_anchor, constant: -16.0),
          glass.width_anchor.constraint_less_than_or_equal_to_anchor(safe.width_anchor, multiplier: 0.45)
        ]
        place_glass
      end

      def place_glass
        now, before = sideways? ? [@lying, @upright] : [@upright, @lying]
        C::NSLayoutConstraint.deactivate_constraints(before)
        C::NSLayoutConstraint.activate_constraints(now)
      end
    end

    # A cake that somebody can look at from near.
    class CakePage < C::UIViewController
      adopt :UIScrollViewDelegate

      attr_accessor :cake, :at, :scenery

      # `foot` is how many points above the toolbar something floats over, and `side` how many beside
      # the trailing edge.
      def keep_clear(foot, side)
        @room = [foot, side]
        keep_the_cake_clear
      end

      def view_did_layout_subviews
        super
        keep_the_cake_clear
      end

      def self.for(cakes, at, scenery)
        new.tap do |page|
          page.scenery = scenery
          page.cake = cakes.fetch(at)
          page.at = at
        end
      end

      # The counter goes on to the edges of the screen. What shows of it at the sides, and under the top
      # bar of an iPhone held upright, is drawn from its edges by UIKit. Below, it is the counter itself,
      # since a cake that stood low would show again, mirrored, under the toolbar. Held sideways, an
      # iPhone has no height for the room that a mirrored top bar takes, so it is the counter there too.
      def view_did_load
        super
        counter = C::UIBackgroundExtensionView.new
        counter.automatically_places_content_view = false
        Kit.fill(view, counter)
        scroll = C::UIScrollView.new
        scroll.maximum_zoom_scale = 4.0
        scroll.delegate = self
        # The picture keeps clear of the bars by itself.
        scroll.content_inset_adjustment_behavior = C::UIScrollViewContentInsetAdjustmentNever
        counter.content_view = scroll
        scroll.translates_autoresizing_mask_into_constraints = false
        safe = counter.safe_area_layout_guide
        C::NSLayoutConstraint.activate_constraints([
          scroll.bottom_anchor.constraint_equal_to_anchor(counter.bottom_anchor),
          scroll.leading_anchor.constraint_equal_to_anchor(safe.leading_anchor), scroll.trailing_anchor.constraint_equal_to_anchor(safe.trailing_anchor)
        ])
        @below_the_bar = scroll.top_anchor.constraint_equal_to_anchor(safe.top_anchor)
        @to_the_top = scroll.top_anchor.constraint_equal_to_anchor(counter.top_anchor)
        @picture = CakeOnCounter.for(cake.look)
        @picture.scenery = scenery
        register_for_trait_changes([C::UITraitUserInterfaceStyle], with_action: :show_again)
        # Drawn large enough to stay sharp from near.
        @picture.content_scale_factor = 8.0
        Kit.fill(scroll, @picture, scroll.content_layout_guide)
        @picture.width_anchor.constraint_equal_to_anchor(scroll.frame_layout_guide.width_anchor).active = true
        @picture.height_anchor.constraint_equal_to_anchor(scroll.frame_layout_guide.height_anchor).active = true
      end

      def show_again = @picture.set_needs_display

      def view_for_zooming_in_scroll_view(_scroll) = @picture

      private

      def keep_the_cake_clear
        return unless @picture

        sideways = trait_collection.vertical_size_class == C::UIUserInterfaceSizeClassCompact
        now, before = sideways ? [@to_the_top, @below_the_bar] : [@below_the_bar, @to_the_top]
        before.active = false
        now.active = true
        foot, side = @room || [0, 0]
        covered = view.safe_area_insets
        @picture.keep_clear(foot + covered.bottom, side, covered.top)
      end
    end
  end
end
