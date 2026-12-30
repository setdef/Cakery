# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # A window's toolbar, which somebody can change. AppKit asks for each item by its name.
    class Toolbar < Step::NSObject
      adopt :NSToolbarDelegate, :NSSearchFieldDelegate

      SPACE = Step::NSToolbarFlexibleSpaceItemIdentifier

      attr_reader :bar

      # `items` are the names of those that it has until somebody changes it, and `more` of others
      # to choose from. The block gives the text that the sharing button shares. `together` is a
      # Together, for a bar that has "together".
      def initialize(bar, items, more: [], desk: nil, split: nil, together: nil, &shared)
        super()
        @items = items
        @more = more
        @desk = desk
        @split = split
        @together = together
        @shared = shared
        @bar = bar
        bar.delegate = self
        bar.allows_user_customization = true
        bar.display_mode = Step::NSToolbarDisplayModeIconOnly
      end

      def toolbar_default_item_identifiers(_toolbar) = @items
      def toolbar_allowed_item_identifiers(_toolbar) = (@items + @more + [SPACE, Step::NSToolbarSpaceItemIdentifier]).uniq

      def toolbar(_toolbar, item_for_item_identifier:, will_be_inserted_into_toolbar:)
        case item_for_item_identifier
        when "new" then button("new", Named[:orders, :new_order], "plus", "newOrder:")
        when "advance" then button("advance", Named[:orders, :move_on], "arrow.right.circle", "advanceOrder:")
        when "paid" then button("paid", Named[:orders, :mark_as_paid], "dollarsign.circle", "togglePaid:")
        when "print" then button("print", Named[:orders, :print], "printer", "printPaper:")
        when "export" then button("export", Named[:orders, :export], "square.and.arrow.down", "exportPaper:")
        when "zoom" then zoom
        when "more" then more
        when "together" then @together&.then { |one| will_be_inserted_into_toolbar ? one.item : button("together", one.title, "person.2", "showPeople:") }
        when "share" then share
        when "search" then search
        when "inspector separator" then separator
        end
      end

      # Puts the keyboard in the search field.
      def begin_search = bar.items.to_a.grep(Step::NSSearchToolbarItem).first&.begin_search_interaction

      # What somebody typed into the search field, as they type.
      def control_text_did_change(notification) = find(notification.object.string_value)

      def when_searching(&block) = @searching = block
      def when_searched(&block) = @searched = block

      # Return goes from the search field to what it found, and Escape to all orders again.
      def control(_field, text_view:, do_command_by_selector:)
        return false unless %w[insertNewline: cancelOperation:].include?(do_command_by_selector)

        search_for("") if do_command_by_selector == "cancelOperation:"
        @searched&.call
        true
      end

      def search_for(text)
        bar.items.to_a.grep(Step::NSSearchToolbarItem).first&.search_field&.string_value = text
        find(text)
      end

      def items_for_sharing_service_picker_toolbar_item(_item) = [@shared.call].compact

      private

      # The block leads to the orders, from wherever somebody is.
      def find(text)
        @desk.find.look_for(text)
        @searching&.call unless text.empty?
        @desk.tell(:search)
      end

      def button(name, label, symbol, action)
        Step::NSToolbarItem.alloc.init_with_item_identifier(name).tap do |item|
          name_item(item, label)
          item.image = Build.symbol(symbol, label)
          item.action = action
          item.bordered = true
        end
      end

      # The names in the toolbar, in the sheet that changes it, and beside the pointer.
      def name_item(item, label) = item.label = item.palette_label = item.tool_tip = label

      # The menu that an order has everywhere.
      def more
        Step::NSMenuToolbarItem.alloc.init_with_item_identifier("more").tap do |item|
          name_item(item, Named[:orders, :order])
          item.image = Build.symbol("ellipsis.circle", Named[:orders, :order])
          item.menu = Menus.context(Menus.presenter.order)
        end
      end

      # Closer to the cake, and further from it.
      def zoom
        Step::NSToolbarItemGroup.alloc.init_with_item_identifier("zoom").tap do |group|
          name_item(group, Named[:orders, :zoom])
          group.subitems = [button("zoom out", Named[:orders, :zoom_out], "minus.magnifyingglass", "zoomOut:"), button("zoom in", Named[:orders, :zoom_in], "plus.magnifyingglass", "zoomIn:")]
        end
      end

      def share
        Step::NSSharingServicePickerToolbarItem.alloc.init_with_item_identifier("share").tap do |item|
          name_item(item, Named[:orders, :share])
          item.delegate = self
        end
      end

      def search
        Step::NSSearchToolbarItem.alloc.init_with_item_identifier("search").tap do |item|
          name_item(item, Named[:orders, :search])
          # The field that AppKit makes would keep its delegate, and so the window, until the app ends.
          item.search_field = search_field
        end
      end

      # AppKit asks for a field that is complete before the item gets it.
      def search_field
        Step::NSSearchField.new.tap do |field|
          field.delegate = self
          field.accessibility_label = Named[:orders, :search_orders]
          field.placeholder_string = @desk.found.hint
        end
      end

      # A line that stays over the edge of the inspector.
      def separator = Step::NSTrackingSeparatorToolbarItem.tracking_separator_toolbar_item_with_identifier("inspector separator", split_view: @split, divider_index: 1)
    end
  end
end
