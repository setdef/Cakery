# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "../apple/collaborating"

module Bakery
  module MacOS
    # The Collaboration button in the toolbar, which leads to where the owner changes who is in the
    # bakery, and a guest leaves.
    class Together < Step::NSObject
      include Collaborating
      adopt :SWCollaborationViewDelegate, :NSPopoverDelegate

      # Of the list, in points. The system's popover has 298.
      WIDTH = 280
      # Of the app's popover, in points, as the system's has it. A list that is longer scrolls.
      HIGHEST = 450

      # `people` and `share` each are a controller and its view model, of who is in the bakery and of how it is shared, `invitations` an
      # Invitations, and `office` answers `show_people`.
      def initialize(people, share, invitations, office)
        super()
        @people = people
        @invitations = invitations
        @office = office
        share.first.watch { show }
      end

      # A place in the toolbar. In a narrow window, it is the first to go into the menu there.
      def item
        item = Step::NSToolbarItem.alloc.init_with_item_identifier("together")
        item.label = item.palette_label = item.tool_tip = title
        item.visibility_priority = Step::NSToolbarItemVisibilityPriorityLow
        begin_in(item)
      end

      def collaboration_view_should_present_popover(view) = opens?(view)
      def collaboration_view_did_dismiss_popover(_view) = closed

      def show_people(_sender)
        popover = @popover
        popover ? popover.close : @view&.dismiss_popover(nil)
        @office.show_people(nil)
      end

      def popover_did_close(_notification)
        @popover = nil
        closed
      end

      # Collaborating asks for these.
      def wear(item, view)
        item.view = view
        item.menu_form_representation = view.menu_form_representation.tap { |entry| entry.title = title }
        name(view)
      end

      # The system's button has no name (macOS 27.2.1).
      def name(view) = Build.within(view, Step::NSAccessibilityButtonRole).each { |button| button.accessibility_label = people.spoken }

      def list = Build.width(Build.column(Build.button("#{title}…", self, :show_people), spacing: 10).tap { |list| list.edge_insets = Step::NSEdgeInsets[12, 16, 12, 16] }, WIDTH)
      def scrolling(list) = list
      def row = Build.column(Build.label(""), Build.note(""), spacing: 1)
      def write(row, colleague) = row.arranged_subviews.to_a.zip([colleague.name, colleague.role]) { |label, text| label.string_value = text }

      def high(list)
        page = TopDown.new
        scroll = Build.scroll(page)
        # The page is as wide as what shows of it, and as high as the list.
        Build.cover(page, list)
        page.translates_autoresizing_mask_into_constraints = false
        Step::NSLayoutConstraint.activate_constraints([page.top_anchor.constraint_equal_to_anchor(scroll.content_view.top_anchor), page.leading_anchor.constraint_equal_to_anchor(scroll.content_view.leading_anchor)])
        Build.height(Build.width(scroll, WIDTH), HIGHEST)
      end

      # From the menu of a narrow window, there is no view to show it at.
      def open_without_share(view, list)
        return show_people(nil) || closed unless view.window

        page = Step::NSViewController.new
        page.view = list.fitting_size.height > HIGHEST ? high(list) : list
        @popover = popover = Step::NSPopover.new
        popover.content_view_controller = page
        popover.behavior = Step::NSPopoverBehaviorTransient
        popover.delegate = self
        popover.show_relative_to_rect(view.bounds, of_view: view, preferred_edge: Step::NSMaxYEdge)
      end
    end
  end
end
