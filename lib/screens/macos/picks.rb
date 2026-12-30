# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # Several names, such as the flavors of a cake or what a customer is allergic to: a field
    # to type them in, which completes them, and a menu with each name that there is.
    class Picks < Step::NSObject
      adopt :NSTextFieldDelegate, :NSTokenFieldDelegate

      attr_reader :view, :tokens, :menu

      # `says` is what VoiceOver calls it, and `names` gives the controller and the
      # view model of the Names to choose from, or nil. `more` is
      # the title of an item at the end of the menu, for a name that isn't there, and `unknown`
      # hears of that with what somebody typed, if they did. The block hears of other names.
      def initialize(says, names, width: 168, example: "", more: nil, unknown: nil, &changed)
        super()
        @names = names
        @more = more
        @unknown = unknown
        @changed = changed
        @shown = []
        @tokens = field(says, width, example)
        @menu = pull_down(says)
        @view = Build.row(tokens, menu)
      end

      # The names, with what somebody still types.
      def chosen = look(standing)&.standing.to_a

      # Shows the names that are chosen. Leaves alone what somebody types.
      def show
        typing = tokens.current_editor && chosen != @shown
        put(look&.chosen.to_a, typing:)
      end

      def enabled=(enabled)
        [tokens, menu].each { |control| control.enabled = enabled }
      end

      # The field's action, as somebody leaves it or presses Return.
      def typed(_sender)
        strange = look(standing)&.strange
        take { |controller| choose(controller, chosen) }
        @unknown&.call(strange) if strange
      end

      # The menu's: takes the name that somebody chose, or lets go of it.
      def picked(_sender)
        name = menu.title_of_selected_item or return
        name == @more ? @unknown&.call("") : take { |controller| controller.toggle(name, chosen) }
      end

      def token_field(_field, completions_for_substring: nil, index_of_token: nil, index_of_selected_item: nil, should_add_objects: nil, at_index: nil)
        return look([], completions_for_substring.to_s)&.completing.to_a unless should_add_objects

        # They stand in the field a turn later. Somebody has yet to leave it then, and AppKit sends the
        # field's action only as they do.
        Step.on_main_async { take_what_stands }
        look(should_add_objects.to_a.map(&:to_s))&.standing.to_a
      end

      private

      # The names as they are now, with some texts that stand in the field and the beginning of one, or nil with nothing to choose for.
      def look(standing = [], typed = nil)
        controller, shown = @names.call
        controller&.look(standing, typed)
        shown
      end

      def standing = tokens.object_value.to_a.map(&:to_s)
      def choose(controller, names) = (controller.choose(names) unless names == @shown)

      # Has the block choose names, and shows what became of it, also when nothing did.
      def take
        before = @shown
        @names.call&.first&.then { |controller| yield controller }
        put(look&.chosen.to_a)
        @changed&.call unless @shown == before
      end

      # Chooses the names that stand in the field, and leaves whoever types there alone.
      def take_what_stands
        names = chosen
        return if names == @shown || !tokens.current_editor

        @names.call&.first&.choose(names)
        put(look&.chosen.to_a, typing: true)
        @changed&.call
      end

      # To give a field what it has already would still move the place where somebody types.
      def put(names, typing: false)
        @shown = names
        tokens.object_value = names unless typing || tokens.object_value.to_a.map(&:to_s) == names
        fill_menu(names)
      end

      def field(says, width, example)
        Step::NSTokenField.new.tap do |tokens|
          tokens.delegate = self
          tokens.target = self
          tokens.action = :typed
          tokens.cell&.sends_action_on_end_editing = true
          tokens.placeholder_string = example
          tokens.accessibility_label = says
          # Room for a second line, since two names are often wider than the field.
          Build.height(Build.width(tokens, width), 46)
        end
      end

      def pull_down(says)
        Step::NSPopUpButton.alloc.init_with_frame(Step::CGRect[0, 0, 0, 0], pulls_down: true).tap do |button|
          button.target = self
          button.action = :picked
          button.accessibility_label = Named[:orders, :choose_some, says.downcase]
          Build.width(button, 44)
        end
      end

      # Every name, with a mark at those that are chosen.
      def fill_menu(names)
        menu.remove_all_items
        menu.add_items_with_titles(["", *look&.all.to_a])
        menu.item_at_index(0).image = Build.symbol("list.bullet", menu.accessibility_label.to_s)
        names.each { |name| menu.item_with_title(name).state = Step::NSControlStateValueOn }
        return unless @more

        menu.menu&.add_item(Step::NSMenuItem.separator_item)
        menu.add_item_with_title(@more)
      end
    end
  end
end
