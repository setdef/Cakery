# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "weakref"
require_relative "order_actions"

module Bakery
  module IOS
    # A list of orders in sections. A row looks the same in every list, opens its order,
    # and can be swiped, dragged, and asked for its menu.
    #
    # UIKit keeps the blocks that it gets for a list, and a block holds whatever made it, so none of
    # them holds these rows. The list does, by its delegate, which Ruby can see.
    class OrderRows
      # What the layout of a list asks for the swipes of a row. A list has its layout before it can
      # have rows, and UIKit can keep the layout for longer than the list.
      class Swipes
        def rows = (@rows.__getobj__ if @rows&.weakref_alive?)

        def rows=(rows)
          @rows = rows && ::WeakRef.new(rows)
        end

        def swipe(path) = rows&.swipe(path)
        def swipe_on(path) = rows&.swipe_on(path)
      end

      # The layout of a list with such rows, which asks the Swipes.
      def self.layout(swipes)
        settings = C::UICollectionLayoutListConfiguration.alloc.init_with_appearance(C::UICollectionLayoutListAppearanceInsetGrouped)
        settings.header_mode = C::UICollectionLayoutListHeaderModeSupplementary
        settings.trailing_swipe_actions_configuration_provider = ->(path) { swipes.swipe(path) }
        settings.leading_swipe_actions_configuration_provider = ->(path) { swipes.swipe_on(path) }
        C::UICollectionViewCompositionalLayout.layout_with_list_configuration(settings)
      end

      # How many pictures of cakes a list remembers. One takes a tenth of a megabyte.
      PICTURES = 40

      # With `acts`, each row has a button that moves its order on. `opens` opens the order of a row that
      # somebody taps, where that isn't the way from every screen. `notes` has a line of an order's own for
      # this list, by its id.
      def initialize(list, actions, acts: false, opens: actions, notes: {})
        @list = list
        @actions = actions
        @opens = opens
        @notes = notes
        @acts = acts
        @filled = {}
        @pictures = {}
        @source = source
        touches = OrderTouches.new(self)
        # A list with nothing in it would have another color than one with orders.
        list.background_color = C::UIColor.system_grouped_background_color
        list.delegate = touches
        list.drag_delegate = touches
        list.drag_interaction_enabled = true
      end

      # Shows orders by the title of their section. A row that has all of it already stays as it is,
      # since most acts change one order, and to fill the others again takes longer than the rest of an act.
      # A list whose orders are others each time isn't `moving`: UIKit takes some 15 ms on an iPhone
      # to show how each row gets to its place, though none of them says anything to somebody.
      def show(sections, moving: true)
        others = sections.values.flatten.map(&:id).select { |id| @filled.key?(id) && @filled[id] != parts(@actions.order(id)) }
        shown = @source.snapshot.item_identifiers.to_a
        snapshot = C::NSDiffableDataSourceSnapshot.new
        snapshot.append_sections_with_identifiers(sections.keys)
        sections.each { |title, orders| snapshot.append_items_with_identifiers(orders.map(&:id), into_section_with_identifier: title) }
        snapshot.reconfigure_items_with_identifiers(others & shown)
        @source.apply_snapshot(snapshot, animating_differences: moving && Kit.motion? && !@list.window.nil?)
      end

      # Lets go of what makes the rows, which has blocks that hold this.
      def let_go = @source = @actions = @opens = @list = @filled = @pictures = nil

      def open(path) = @opens.open(number_at(path))
      def advance(number, source) = @actions&.advance(number, source)
      def dragged(path) = @actions.dragged(number_at(path))
      def context_menu(path) = @actions.context_menu(number_at(path), cell_at(path))
      def swipe(path) = @actions.swipe(number_at(path), cell_at(path))
      def swipe_on(path) = @actions.swipe_on(number_at(path), cell_at(path))

      # The cell of a row, as the list asks for it, and the title of its section.
      def row(cell, number) = fill(cell, @actions.order(number))
      def title(view, path)
        content = C::UIListContentConfiguration.header_configuration
        content.text = @source.section_identifier_for_index(path.section)
        view.content_configuration = content
      end

      # Made here, since a block holds whatever made it.
      def self.filling(rows) = ->(cell, _path, number) { rows.row(cell, number) }
      def self.titling(rows) = ->(view, _kind, path) { rows.title(view, path) }
      def self.cells(cell) = ->(list, path, number) { list.dequeue_configured_reusable_cell_with_registration(cell, for_index_path: path, item: number) }
      def self.headers(header) = ->(list, _kind, path) { list.dequeue_configured_reusable_supplementary_view_with_registration(header, for_index_path: path) }

      private

      def number_at(path) = @source.item_identifier_for_index_path(path)
      def cell_at(path) = @list.cell_for_item_at_index_path(path) || @list

      def source
        itself = ::WeakRef.new(self)
        cell = C::UICollectionViewCellRegistration.registration_with_cell_class(C::UICollectionViewListCell, &OrderRows.filling(itself))
        rows = C::UICollectionViewDiffableDataSource.alloc.init_with_collection_view(@list, &OrderRows.cells(cell))
        rows.supplementary_view_provider = OrderRows.headers(header(itself))
        rows
      end

      def header(rows)
        C::UICollectionViewSupplementaryRegistration.registration_with_supplementary_class(
          C::UICollectionViewListCell, element_kind: C::UICollectionElementKindSectionHeader, &OrderRows.titling(rows)
        )
      end

      # What a row of an order shows.
      def parts(order) = order.line.then { |line| [line.customer, line.summary, @notes[order.id], line.look, order.act, order.short_act, order.hindrance, Kit.large_text?(@list)] }

      def fill(row, order)
        @filled[order.id] = parts(order)
        line = order.line
        content = C::UIListContentConfiguration.subtitle_cell_configuration
        content.text = line.customer
        content.secondary_text = [@notes[order.id], line.summary].compact.join("\n")
        content.secondary_text_properties.color = C::UIColor.secondary_label_color
        unless Kit.large_text?(@list)
          content.image = picture(line.look)
          content.image_properties.reserved_layout_size = C::CGSize[52, 52]
        end
        row.content_configuration = content
        row.accessories = [*(act(order) if @acts), C::UICellAccessoryDisclosureIndicator.new]
      end

      # The picture of a cake, which takes as long to draw as the rest of its row to fill. Whoever ends a
      # search has the rows again that were there before it.
      def picture(cake)
        kept = @pictures.delete(cake.likeness) || CakeView.image(cake, C::CGSize[52, 52])
        @pictures.shift if @pictures.size >= PICTURES
        @pictures[cake.likeness] = kept
      end

      # Made here, since a block holds the variables of the method that made it, and UIKit keeps the
      # cells of a list for longer than the list. An order leads to all of the bakery.
      def self.advancing(rows, id) = ->(action) { rows.advance(id, action.sender) if rows.weakref_alive? }

      # The largest text leaves no room beside it, and the order has the button too.
      def act(order)
        return if Kit.large_text?(@list) || order.hindrance

        look = C::UIButtonConfiguration.tinted_button_configuration
        look.title = order.short_act
        look.button_size = C::UIButtonConfigurationSizeSmall
        look.corner_style = C::UIButtonConfigurationCornerStyleCapsule
        button = C::UIButton.button_with_configuration(look, primary_action: nil)
        Kit.on_change(button, C::UIControlEventPrimaryActionTriggered, &OrderRows.advancing(::WeakRef.new(self), order.id))
        button.accessibility_label = "#{order.act}, #{order.customer}"
        button.size_to_fit
        C::UICellAccessoryCustomView.alloc.init_with_custom_view(button, placement: C::UICellAccessoryPlacementTrailing)
      end
    end

    # What UIKit asks as somebody touches a row.
    class OrderTouches < C::NSObject
      adopt :UICollectionViewDelegate, :UICollectionViewDragDelegate

      def initialize(rows)
        super()
        @rows = rows
      end

      # The methods of both protocols start with collectionView:, so in Ruby they are one.
      def collection_view(list, did_select_item_at_index_path: nil, items_for_beginning_drag_session: nil, at_index_path: nil,
                          context_menu_configuration_for_items_at_index_paths: nil, point: nil)
        return [@rows.dragged(at_index_path)] if items_for_beginning_drag_session
        return context_menu_configuration_for_items_at_index_paths.first_object&.then { |path| @rows.context_menu(path) } if context_menu_configuration_for_items_at_index_paths

        list.deselect_item_at_index_path(did_select_item_at_index_path, animated: true)
        @rows.open(did_select_item_at_index_path)
      end
    end

    # A ListScreen that is a list of orders, as Today is. It makes its OrderRows once UIKit has loaded
    # its view, and hands them to the Swipes.
    module OrderList
      attr_accessor :actions, :swipes

      def self.included(screen)
        super
        screen.extend(Making)
      end

      # How a screen of such a class is made.
      module Making
        def for(counter, actions)
          swipes = OrderRows::Swipes.new
          list = alloc.init_with_collection_view_layout(OrderRows.layout(swipes))
          list.swipes = swipes
          list.counter = counter
          list.actions = actions
          list
        end
      end

      def let_go_of_rows
        super
        swipes.rows&.let_go
        swipes.rows = nil
      end
    end
  end
end
