# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # The menus. An item has no target, so AppKit gives its action to whatever has the
    # keyboard, then to the window and its delegate, and at last to the Office.
    module Menus
      HOLDING = { command: Step::NSEventModifierFlagCommand, option: Step::NSEventModifierFlagOption, shift: Step::NSEventModifierFlagShift, control: Step::NSEventModifierFlagControl }.freeze

      class << self
        # Presents what is in each menu.
        attr_accessor :presenter
      end

      # The NSMenu of a Menu.
      def self.menu(given)
        Step::NSMenu.alloc.init_with_title(given.title).tap do |menu|
          given.items.each { |item| menu.add_item(item ? item(item) : Step::NSMenuItem.separator_item) }
        end
      end

      # The menu that a thing gives for a click with Control. It has only what the thing can be
      # asked to do now, and leaves the keys to the menu bar.
      def self.context(given)
        menu(given).tap do |menu|
          menu.item_array.to_a.each { |item| item.key_equivalent = "" }
          delegate = OnlyWhatApplies.new
          menu.delegate = delegate
          menu.autoenables_items = false
        end
      end

      # The NSMenuItem of a Command, or of a Menu in another one.
      def self.item(given)
        return plain(given.title, nil).tap { |holder| holder.submenu = menu(given) } if given.respond_to?(:items)

        plain(given.title, given.act).tap do |item|
          item.key_equivalent = given.key
          item.key_equivalent_modifier_mask = given.holding.sum { |key| HOLDING.fetch(key) }
        end
      end

      # One with no key.
      def self.plain(title, action) = Step::NSMenuItem.alloc.init_with_title(title, action:, key_equivalent: "")

      # Whether something answers the action of an item where the keyboard is, and says that the item is on.
      def self.applies?(item)
        target = Step::NSApplication.shared_application.target_for_action(item.action, to: nil, from: item) or return false
        return target.validate_menu_item(item) if target.responds_to_selector("validateMenuItem:")

        !target.responds_to_selector("validateUserInterfaceItem:") || target.validate_user_interface_item(item)
      end

      # The menu bar, with more menus before Window and Help. AppKit adds the windows to the
      # Window menu, services to theirs, and a search to Help.
      def self.install(app, more = [])
        bar = presenter.bar(Sidebar::ROOMS)
        app.main_menu = Step::NSMenu.alloc.init_with_title("")
        [*bar.first(bar.size - 2), *more, *bar.last(2)].each { |menu| app.main_menu.add_item(item(menu)) }
        app.windows_menu = app.main_menu.item_with_title(Named[:menus, :window]).submenu
        app.services_menu = app.main_menu.item_at_index(0).submenu.item_with_title(Named[:menus, :services]).submenu
        app.help_menu = app.main_menu.item_with_title(Named[:menus, :help]).submenu
      end
    end

    # Hides what a thing can't be asked to do, as AppKit is about to show its menu.
    class OnlyWhatApplies < Step::NSObject
      adopt :NSMenuDelegate

      def menu_needs_update(menu)
        menu.item_array.to_a.reject(&:separator_item?).each { |item| item.hidden = !Menus.applies?(item) }
      end
    end
  end
end
