# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # The way to the help, whose pages are in a window beside the office. An app that has no pages yet
    # offers nothing of this.
    class HelpWindow < Step::NSObject
      adopt :NSAlertDelegate, :NSUserInterfaceItemSearching, :NSMenuDelegate

      # What two commands of the menu bar are called while the help is in front.
      TITLES = { "findOrders:" => Named[:help, :find_in_page_in_the_menu], "zoomToFit:" => Named[:help, :actual_size] }.freeze

      # `help` is the controller and the view model of the help, as Around#help gives them, and `memory` a Memory. `searched` is another
      # such pair for the search of the Help menu, which macOS runs on a thread of its own.
      def initialize(help, memory, searched: help)
        super()
        @controller, @help = help
        @searched = searched
        @memory = memory
      end

      def there? = Looked.at([@controller, @help]).there

      # Fills the Help menu, whose search then finds the pages too.
      def fill(app)
        return unless there?

        @menu = menu = app.help_menu
        Menus.presenter.help.items.each { |item| menu.add_item(item ? Menus.item(item) : Step::NSMenuItem.separator_item) }
        menu.item_at_index(0).title = @help.title
        # Until there is a window. Going back is for nobody before that.
        menu.item_array.to_a.each { |item| item.target = self if %w[openHelp: openContents:].include?(item.action) }
        menu.delegate = self
        app.register_user_interface_item_search_handler(self)
        view = app.main_menu.item_with_title(Named[:help, :view]).submenu
        find = app.main_menu.item_with_title(Named[:help, :edit]).submenu.item_with_title(Named[:help, :find]).submenu
        @titles = TITLES.keys.to_h { |action| [action, [view, find].flat_map { |menu| menu.item_array.to_a }.find { |item| item.action == action }.title.to_s] }
        [view, find].each { |menu| menu.delegate = self }
      end

      # The window, which has nothing in it before somebody opens it. It takes some 40 ms to make, which
      # the app doesn't spend as it opens.
      def panel = @panel ||= make_panel

      # Makes the window, without which nothing of the Help menu works while an alert waits.
      def get_ready = there? && panel

      # As AppKit is about to show a menu.
      def menu_needs_update(menu)
        return get_ready if menu == @menu

        titles = @panel&.key_window? ? TITLES : @titles
        menu.item_array.to_a.each { |item| titles[item.action.to_s]&.then { |title| item.title = title } }
      end

      def open_help(_sender) = open
      def open_contents(_sender = nil) = show(about(nil))
      def open_about(sender) = open(sender.identifier.to_s.to_sym)
      # Opens the page about something, or the help where somebody left it.
      def open(topic = nil) = show(topic && about(topic))
      # Opens the page at a path, or the contents where there is none.
      def open_page(path)
        @controller.open(path)
        show(@help.page)
      end

      # A round button with a question mark, which leads to the page about something, or nil.
      def button(topic)
        return unless there?

        Build.button("", self, :open_about).tap do |button|
          button.bezel_style = Step::NSBezelStyleHelpButton
          button.identifier = topic.to_s
          button.accessibility_label = Named[:help, :help]
        end
      end

      # Gives an alert the same button.
      def offer(alert, topic = nil)
        return unless there?

        # For the key of the help, which AppKit looks up without asking for the menu.
        get_ready
        alert.shows_help = true
        alert.help_anchor = about(topic)&.path.to_s
        alert.delegate = self
      end

      def alert_show_help(alert)
        open_page(alert.help_anchor.to_s)
        true
      end

      # The search in the Help menu asks on a thread of its own, and shows what it gets there with the
      # items of the menus.
      def search_for_items_with_search_string(words, result_limit:, matched_item_handler:)
        controller, found = @searched
        controller.look_up(words.to_s)
        matched_item_handler.call(found.pages.first(result_limit).map(&:path))
      end

      def localized_titles_for_item(path) = [at(path.to_s)&.title].compact
      def perform_action_for_item(path) = at(path.to_s)&.then { |page| show(page) }

      def show_all_help_topics_for_search_string(words)
        show(nil) { reader.search_for(words.to_s) }
      end

      # What is in the window, or nil before somebody has opened it, since WebKit takes a while to load.
      def reader? = !@reader.nil?
      def reader = @reader ||= HelpReader.new([@controller, @help], panel, @memory)

      private

      # The page about something, or with nil, the contents, and the one at a path, or nil.
      def about(topic)
        @controller.look_at(topic)
        @help.page
      end

      def at(path)
        @controller.find(path)
        @help.page
      end

      # The window comes at once, and WebKit is loaded after that, the first time. The block is for what
      # comes once the reader is there.
      def show(page, &after)
        panel.make_key_and_order_front(nil)
        soon do
          reader.show(page)
          after&.call
        end
      end

      # In the next turn of the app the first time, also while an alert waits.
      def soon(&work)
        return yield if reader?

        Step::NSRunLoop.main_run_loop.add_timer(Step::NSTimer.timer_with_time_interval(0, repeats: false) { |_timer| work.call }, for_mode: Step::NSRunLoopCommonModes)
      end

      def make_panel
        HelpPanel.for(self).tap do |panel|
          @menu&.item_array.to_a.each { |item| item.target = panel if item.action }
          panel.title = @help.title
          @memory.window(panel, "help") { panel.stand_beside }
        end
      end
    end
  end
end
