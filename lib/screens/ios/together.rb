# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "kit"
require_relative "../apple/collaborating"

module Bakery
  module IOS
    # The Collaboration button in a bar of Today, which leads to where the owner changes who is in
    # the bakery, and a guest leaves.
    class Together < C::NSObject
      include Collaborating
      adopt :SWCollaborationViewDelegate

      # `people` is the controller and the view model of who is in the bakery, and `invitations` an Invitations.
      def initialize(people, invitations, counter)
        super()
        @people = people
        @invitations = invitations
        @counter = counter
      end

      # A place in the bar.
      def button = begin_in(C::UIBarButtonItem.alloc.init_with_title(title, style: C::UIBarButtonItemStylePlain, target: nil, action: nil))

      # Shows who is there now, where this is the bar for it. Today says so after each change.
      def look(here)
        @here = here
        show
      end

      def collaboration_view_should_present_popover(view) = opens?(view)
      def collaboration_view_did_dismiss_popover(_view) = closed

      # Collaborating asks for these.
      def wear(item, view)
        item.custom_view = view
        name(view)
      end

      # The system calls its button "Collaborate", and leaves out the number (iOS and iPadOS 27.2.1). VoiceOver
      # taps in the middle of what it has selected, and the button takes up all of the view.
      def name(view)
        view.is_accessibility_element = true
        view.accessibility_traits = C::UIAccessibilityTraitButton
        # UIKit writes the item's into the view.
        place&.accessibility_label = view.accessibility_label = people.spoken
      end

      def list
        stack = C::UIStackView.alloc.init_with_arranged_subviews([Together.way_on(title, @counter, @view)])
        stack.axis = C::UILayoutConstraintAxisVertical
        stack.alignment = C::UIStackViewAlignmentLeading
        stack.spacing = 12.0
        stack.layout_margins_relative_arrangement = true
        stack.directional_layout_margins = C::NSDirectionalEdgeInsets[12.0, 16.0, 12.0, 16.0]
        stack
      end

      # The system squeezes a view that is higher than its popover can be, as with many people, or in
      # the largest text.
      def scrolling(list)
        scroll = C::UIScrollView.new
        Kit.fill(scroll, list, scroll.content_layout_guide)
        list.width_anchor.constraint_equal_to_anchor(scroll.frame_layout_guide.width_anchor).active = true
        height = scroll.frame_layout_guide.height_anchor.constraint_equal_to_anchor(list.height_anchor)
        height.priority = C::UILayoutPriorityDefaultLow
        height.active = true
        scroll
      end

      def row
        C::UIStackView.alloc.init_with_arranged_subviews([Kit.label(""), Kit.label("", C::UIFontTextStyleSubheadline, color: C::UIColor.secondary_label_color)]).tap do |row|
          row.axis = C::UILayoutConstraintAxisVertical
        end
      end

      def write(row, colleague) = row.arranged_subviews.to_a.zip([colleague.name, colleague.role]) { |label, text| label.text = text }

      # The page that the button leads to has the same list, with room for each size of text.
      def open_without_share(_view, _list)
        @counter.tabs.go_on(:people)
        closed
      end

      # The button in the popover. UIKit keeps its block, which holds every variable of the method that
      # made it, so neither the list nor this object is one there.
      def self.way_on(title, counter, view)
        look = C::UIButtonConfiguration.gray_button_configuration
        look.title = "#{title}…"
        C::UIButton.button_with_configuration(look, primary_action: Kit.action("#{title}…", &leading(counter, view)))
      end

      def self.leading(counter, view) = ->(_action) { view.dismiss_popover(-> { counter.tabs.go_on(:people) }) }

      private

      def wanted? = @here && super
    end
  end
end
