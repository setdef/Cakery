# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "screen"
require_relative "order_rows"

module Bakery
  module IOS
    # Which days have room, and the orders of the day that somebody chose: one above the
    # other on a page that scrolls, or side by side where an iPhone is held sideways, unless the
    # largest text needs all of its width.
    class Calendar < C::UIViewController
      include ListScreen

      attr_accessor :month, :day

      def self.for(counter, actions)
        new.tap do |calendar|
          calendar.counter = counter
          calendar.day = DayOrders.for(counter, actions)
          calendar.month = Month.for(counter)
        end
      end

      def view_did_load
        super
        self.title = Named[:orders, :calendar]
        @controller, @shown = counter.house.plan
        view.background_color = C::UIColor.system_grouped_background_color
        navigation_item.large_title_display_mode = C::UINavigationItemLargeTitleDisplayModeNever
        [month, day].each { |part| add_child_view_controller(part) }
        @both = Kit.stack([month.view, day.view], spacing: 0.0)
        put_on_page
        [month, day].each { |part| part.did_move_to_parent_view_controller(self) }
        arrange
        register_for_trait_changes([C::UITraitVerticalSizeClass, C::UITraitPreferredContentSizeCategory], with_action: :arrange)
        refresh
      end

      def go_to_today(_sender) = choose(@shown.today)

      def refresh(what = :orders)
        return unless what == :orders

        @controller.look
        navigation_item.right_bar_button_items = [changing(Kit.bar_button(Named[:orders, :new_order], "plus", &Kit.leading(counter, :new_order_on_day))), undo_button]
        navigation_item.left_bar_button_item = @shown.date == @shown.today ? nil : C::UIBarButtonItem.alloc.init_with_title(Named[:orders, :today], style: C::UIBarButtonItemStylePlain, target: self, action: :go_to_today)
      end

      # The day gets the room that is left under the month, or all that its orders take.
      def view_did_layout_subviews
        super
        return if sideways?

        left = @page.bounds.size.height - @page.adjusted_content_inset.bottom - month.height
        give(@heights.first, month.height)
        give(@heights.last, [day.height, left].max)
      end

      # An iPhone held sideways has no room for one above the other.
      def arrange
        @heights.each { |height| height.active = !sideways? }
        @low.active = sideways?
        day.collection_view.scroll_enabled = sideways?
        pullable(sideways? ? day.collection_view : @page)
        @both.axis = sideways? ? C::UILayoutConstraintAxisHorizontal : C::UILayoutConstraintAxisVertical
        @both.distribution = sideways? ? C::UIStackViewDistributionFillEqually : C::UIStackViewDistributionFill
      end

      def choose(date)
        @controller.choose(date)
        [self, month, day].each(&:refresh)
        view.set_needs_layout
      end

      private

      # Only the one of the two that scrolls can be pulled down.
      def pullable(list)
        return if list.refresh_control

        [@page, day.collection_view].each { |other| other.refresh_control = nil }
        Looking.pullable(list, counter.share, self)
      end

      def sideways? = trait_collection.vertical_size_class == C::UIUserInterfaceSizeClassCompact && !Kit.large_text?(self)

      def put_on_page
        @page = C::UIScrollView.new
        @page.translates_autoresizing_mask_into_constraints = false
        view.add_subview(@page)
        safe = view.safe_area_layout_guide
        C::NSLayoutConstraint.activate_constraints([
          @page.top_anchor.constraint_equal_to_anchor(safe.top_anchor), @page.bottom_anchor.constraint_equal_to_anchor(view.bottom_anchor),
          @page.leading_anchor.constraint_equal_to_anchor(safe.leading_anchor), @page.trailing_anchor.constraint_equal_to_anchor(safe.trailing_anchor)
        ])
        Kit.fill(@page, @both, @page.content_layout_guide)
        @both.width_anchor.constraint_equal_to_anchor(@page.frame_layout_guide.width_anchor).active = true
        @low = @both.height_anchor.constraint_equal_to_anchor(safe.height_anchor)
        @heights = [month, day].map { |part| part.view.height_anchor.constraint_equal_to_constant(400.0) }
      end

      # A constraint that is set again has UIKit lay out again.
      def give(constraint, height)
        constraint.constant = height if (constraint.constant - height).abs > 0.5
      end
    end

    # A month, with a mark at each day that has orders. A full day has another shape too,
    # since not everybody can tell the colors apart.
    class Month < C::UIViewController
      include ListScreen

      adopt :UICalendarViewDelegate, :UICalendarSelectionSingleDateDelegate

      def self.for(counter) = new.tap { |month| month.counter = counter }

      def view_did_load
        super
        @days = C::UICalendarView.new
        @days.calendar = C::NSCalendar.current_calendar
        @days.delegate = self
        @chosen = C::UICalendarSelectionSingleDate.alloc.init_with_delegate(self)
        @days.selection_behavior = @chosen
        # An iPhone held sideways is lower than a month.
        scroll = C::UIScrollView.new
        Kit.fill(view, scroll)
        Kit.fill(scroll, @days, scroll.content_layout_guide)
        @days.width_anchor.constraint_equal_to_anchor(scroll.frame_layout_guide.width_anchor).active = true
        @days.add_interaction(C::UIDropInteraction.alloc.init_with_delegate(OntoDay.new(counter)))
        # UIKit asks for the marks of a month as somebody comes to it, so only those that change from
        # now on have to be drawn again.
        @plan, @day = counter.house.plan
        @marks, @marked = counter.house.marks
        @marks.look
        show_chosen
      end

      def refresh(what = :orders)
        return unless what == :orders

        show_chosen
        redraw_marks
      end

      # What all of its weeks take, at the size of text that somebody chose.
      def height = @days.intrinsic_content_size.height

      def calendar_view(_view, decoration_for_date_components:)
        mark = @marked.marks[date(decoration_for_date_components)] or return
        return C::UICalendarViewDecoration.decoration_with_image(Kit.symbol("xmark.circle.fill"), color: C::UIColor.system_red_color, size: C::UICalendarViewDecorationSizeMedium) if mark == :full

        C::UICalendarViewDecoration.decoration_with_color(C::UIColor.system_green_color, size: C::UICalendarViewDecorationSizeMedium)
      end

      # A second tap on the day gives no date, and leaves it chosen.
      def date_selection(_selection, did_select_date:)
        parent_view_controller.choose(did_select_date ? date(did_select_date) : @day.date)
      end

      private

      def show_chosen
        @plan.look
        @chosen.set_selected_date(parts(@day.date), animated: true)
      end

      # Draws again the marks that changed. Years of orders have thousands of days.
      def redraw_marks
        @marks.look
        changed = @marked.changed
        @days.reload_decorations_for_date_components(changed.map { |date| parts(date) }, animated: true) unless changed.empty?
      end

      def date(parts) = Date.new(parts.year, parts.month, parts.day)

      def parts(date)
        parts = C::NSDateComponents.new
        parts.calendar = C::NSCalendar.current_calendar
        parts.year = date.year
        parts.month = date.month
        parts.day = date.day
        parts
      end
    end

    # The orders of a day.
    class DayOrders < C::UICollectionViewController
      include ListScreen
      include OrderList

      def view_did_load
        super
        @controller, @shown = counter.house.plan
        swipes.rows = OrderRows.new(collection_view, actions)
        collection_view.add_interaction(C::UIDropInteraction.alloc.init_with_delegate(OntoDay.new(counter)))
        Kit.follow_text_size(self, :show_again)
        refresh
      end

      def refresh(what = :orders)
        return unless what == :orders

        @controller.look
        lines = @shown.lines
        swipes.rows.show(lines.empty? ? {} : { @shown.heading => lines })
        self.content_unavailable_configuration = @shown.nothing&.then { |nothing| Kit.unavailable(nothing) { |act| counter.tabs.go_on(act) } }
      end

      # The views in the screen have the new size a moment later than the screen.
      def show_again = C.on_main_async { refresh }

      # What its orders take, or what stands in their place.
      def height = content_unavailable_configuration&.then { |page| height_of(page) } || collection_view.collection_view_layout.collection_view_content_size.height

      private

      def height_of(page)
        room = C::CGSize[view.bounds.size.width, 0]
        C::UIContentUnavailableView.alloc.init_with_configuration(page).system_layout_size_fitting_size(room, with_horizontal_fitting_priority: C::UILayoutPriorityRequired, vertical_fitting_priority: C::UILayoutPriorityFittingSizeLevel).height
      end
    end

    # Moves an order that somebody drops to the day that shows.
    class OntoDay < C::NSObject
      adopt :UIDropInteractionDelegate

      def initialize(counter)
        super()
        @controller, @shown = counter.house.plan
      end

      def drop_interaction(_interaction, can_handle_session: nil, session_did_update: nil, perform_drop: nil)
        if can_handle_session
          @controller.look
          return @shown.movable && !number(can_handle_session).nil?
        end
        return C::UIDropProposal.alloc.init_with_drop_operation(C::UIDropOperationMove) if session_did_update

        @controller.move(number(perform_drop))
      end

      private

      def number(session) = session.local_drag_session&.items&.first_object&.local_object
    end
  end
end
