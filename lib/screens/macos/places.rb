# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # The bakeries that somebody can go to, in the menu bar and at the top of the sidebar. Neither is
    # there before somebody was let into another's.
    module Places
      # Puts them into a menu, with a mark at the one that is open.
      def self.fill(menu, places)
        menu.remove_all_items
        places.each do |place|
          item = menu.add_item_with_title(place.name, action: "goToBakery:", key_equivalent: "")
          item.represented_object = place.id
          item.state = Step::NSControlStateValueOn if place.here
        end
      end

      # Has the menu bar offer them, and who is in the one that is open, in an app that can share.
      def self.offer(app, places, people:)
        file = app.main_menu.item_with_title(Named[:menus, :file]).submenu
        file.item_with_title(Menus.presenter.people).hidden = !people
        item = file.item_with_title(Menus.presenter.places)
        item.hidden = places.empty?
        fill(item.submenu, places)
      end

      # What shows which one is open, and leads to the others.
      def self.bar(places)
        choice = Step::NSPopUpButton.alloc.init_with_frame(Step::CGRect[0, 0, 0, 0], pulls_down: false)
        choice.bordered = false
        choice.accessibility_label = Named[:menus, :bakery]
        menu = choice.menu and fill(menu, places)
        choice.select_item_at_index(places.index(&:here) || 0)
        Step::NSSplitViewItemAccessoryViewController.new.tap { |bar| bar.view = Build.fill(Step::NSView.alloc.init_with_frame(Step::CGRect[0, 0, 170, 32]), choice, margin: 5) }
      end
    end
  end
end
