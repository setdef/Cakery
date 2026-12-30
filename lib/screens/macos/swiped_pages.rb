# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # Shows one cake after another, as somebody swipes with two fingers.
    class SwipedPages < Step::NSObject
      adopt :NSPageControllerDelegate

      attr_reader :cakes

      # The block hears of another page. `foot` is how far above the bottom of a page its cake stands.
      def initialize(foot:, &turned)
        super()
        @foot = foot
        @turned = turned
        @cakes = []
        @pages = Step::NSPageController.new
        @pages.view = Step::NSView.new
        @pages.delegate = self
        @pages.transition_style = Step::NSPageControllerTransitionStyleHorizontalStrip
      end

      # Stays at the page where somebody is, as far as there is one. AppKit raises for a
      # controller without any page, so the last one stays when there is no cake.
      def cakes=(cakes)
        @cakes = cakes
        return if cakes.empty?

        before = index
        @pages.arranged_objects = Array.new(cakes.size) { |place| place }
        @pages.selected_index = before.clamp(0, cakes.size - 1)
      end

      def view = @pages.view
      def index = @pages.selected_index

      def index=(index)
        @pages.selected_index = index
        @turned.call
      end

      # Every object is a cake, so there is one kind of page.
      def page_controller(_pages, identifier_for_object: nil, view_controller_for_identifier: nil, prepare_view_controller: nil, with_object: nil)
        return "cake" if identifier_for_object
        return page if view_controller_for_identifier

        prepare_view_controller.view.cake = with_object && cakes[with_object]
      end

      def page_controller_did_end_live_transition(pages)
        pages.complete_transition
        @turned.call
      end

      private

      # AppKit gives a page its size as somebody goes to it. The first is there before the pages
      # have a size, so it grows with them.
      def page
        Step::NSViewController.new.tap do |page|
          page.view = CakePortrait.new.tap { |portrait| portrait.foot = @foot }
          page.view.autoresizing_mask = Step::NSViewWidthSizable | Step::NSViewHeightSizable
        end
      end
    end
  end
end
