# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "kit"
require_relative "looking"

module Bakery
  module IOS
    # A view controller that shows a part of the bakery.
    module Screen
      attr_accessor :counter

      # Shows the bakery as it stands. Tabs calls it after each change, with what
      # changed: :orders, :pantry, or :oven.
      def refresh(_what = :orders) = nil

      # Takes in that something changed.
      def hear(what) = refresh(what)

      # Lets go of what has the screen, once another bakery has others in its place. A block holds
      # whoever made it, as that of a button does the screen, and Ruby can't see that UIKit has the
      # block. So the screen would stay until the app ends.
      def let_go
        navigation_item.left_bar_button_items = navigation_item.right_bar_button_items = nil
        navigation_item.search_controller&.then { |search| search.search_results_updater = search.search_bar.delegate = nil }
        navigation_item.search_controller = nil
        self.content_unavailable_configuration = nil
        show_instead(nil)
        let_go_of_rows
        # One that is in another controller counts as in use.
        navigation_controller&.view_controllers = []
      end

      def let_go_of_rows
        list = self.list or return
        list.data_source = list.delegate = nil
        list.reload_data
        list.collection_view_layout = C::UICollectionViewFlowLayout.new if list.is_a?(C::UICollectionView)
      end

      # Shows a UIContentUnavailableConfiguration in the place of a list that has nothing, or with nil,
      # the list.
      def show_instead(page)
        list = self.list or return
        list.background_view = page && C::UIView.new
        # The view behind a list has no safe area, and the list's leaves out its title and the tabs.
        Kit.fill(list.background_view, Kit.scrolling(page), list.safe_area_layout_guide) if page
      end

      # The list of the screen, or nil in one that has none.
      def list = is_a?(C::UICollectionViewController) ? collection_view : (table_view if is_a?(C::UITableViewController))

      # Goes back once what the screen is about is gone, such as an order that somebody undid.
      def leave
        pages = navigation_controller or return
        return pages.pop_view_controller_animated(true) if pages.view_controllers.count > 1 && pages.top_view_controller == self

        split_view_controller&.then { |beside| beside.close if pages.view_controllers.first_object == self }
      end

      # A button of a bar that changes the bakery, which is off for somebody who may only look at it.
      def changing(button) = button.tap { button.enabled = counter.at_work.may_change }

      # Takes back what somebody did last. A long press says what that was, and offers to
      # do it again.
      def undo_button = Kit.undo_button(counter.history.manager)
    end

    # A Screen that nobody sees most of the time, such as the list of a tab. It shows what changed
    # as somebody comes back to it, since with years of orders every list that there is takes
    # longer to fill than an act may.
    module ListScreen
      include Screen

      # UIKit hears only of a method that a class has itself.
      def self.included(screen)
        super
        screen.define_method(:view_will_appear) do |animated|
          super(animated)
          catch_up
        end
      end

      def hear(what)
        view.window ? refresh(what) : (@missed ||= []) << what
      end

      private

      def catch_up
        missed = @missed.to_a.uniq
        @missed = nil
        missed.each { |what| refresh(what) }
      end
    end
  end
end
