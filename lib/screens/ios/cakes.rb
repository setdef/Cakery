# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "screen"
require_relative "showcase"

module Bakery
  module IOS
    # Cakes to show a customer who has yet to decide.
    class Cakes < C::UICollectionViewController
      include ListScreen

      def self.for(counter)
        cakes = alloc.init_with_collection_view_layout(layout)
        cakes.counter = counter
        cakes
      end

      # As many beside each other as fit, two on an iPhone held upright, and three on one held sideways.
      def self.layout
        C::UICollectionViewCompositionalLayout.alloc.init_with_section_provider do |_section, environment|
          width = environment.container.effective_content_size.width
          across = [(width / 230).floor, 2].max
          item = C::NSCollectionLayoutItem.item_with_layout_size(size(1.0 / across, C::NSCollectionLayoutDimension.fractional_height_dimension(1.0)))
          row = C::NSCollectionLayoutGroup.horizontal_group_with_layout_size(size(1.0, C::NSCollectionLayoutDimension.absolute_dimension(width / across)), subitems: [item])
          C::NSCollectionLayoutSection.section_with_group(row)
        end
      end

      def self.size(across, height) = C::NSCollectionLayoutSize.size_with_width_dimension(C::NSCollectionLayoutDimension.fractional_width_dimension(across), height_dimension: height)

      def view_did_load
        super
        self.title = Named[:cakes, :cakes]
        @controller, @shown = counter.house.showpieces
        collection_view.register_class(C::UICollectionViewCell, for_cell_with_reuse_identifier: "cake")
        refresh
      end

      # Staff change the cakes, or take the sample's away.
      def refresh(what = :orders)
        return unless what == :orders

        navigation_item.right_bar_button_items = [changing(Kit.bar_button(Named[:cakes, :new_showpiece], "plus", &Kit.leading(counter, :new_showpiece))), undo_button]
        @controller.look
        cakes = @shown.cakes
        # Most changes are to an order, and to draw all of these again takes longer than the rest of an act.
        return if cakes == @cakes && cakes.any?

        @cakes = cakes
        @grid = CakeGrid.new(@cakes, self)
        collection_view.data_source = @grid
        collection_view.delegate = @grid
        collection_view.reload_data
        show_instead(@shown.nothing&.then { |nothing| Kit.unavailable(nothing, symbol: "photo.on.rectangle") { |act| counter.tabs.go_on(act) } })
      end

      def show(at)
        shown = Kit.navigation(Showcase.for(@cakes, at, self))
        shown.navigation_bar.prefers_large_titles = false
        shown.modal_presentation_style = C::UIModalPresentationFullScreen
        present_view_controller(shown, animated: true, completion: nil)
      end

      # The large picture of one, by its id.
      def show_one(id)
        load_view_if_needed
        at = @cakes.index { |showpiece| showpiece.id == id } or return
        presented_view_controller ? dismiss_view_controller_animated(false, completion: -> { show(at) }) : show(at)
      end

      def order_one_like(showpiece) = closing { counter.tabs.new_order(showpiece: showpiece.id) }
      def edit(showpiece) = closing { counter.tabs.edit_showpiece(showpiece.id) }
      # Nobody is asked, since the arrow at the top takes it back.
      def drop(showpiece) = closing { @controller.drop(showpiece.id) }

      # What somebody can do with a cake, in the grid and on the whole screen, unless they may only look.
      def menu(showpiece)
        Kit.menu("", [Kit.action(Named[:cakes, :order_one_like_this], "plus") { order_one_like(showpiece) }, *changes(showpiece)])
      end

      def changes(showpiece)
        [Kit.action(Named[:cakes, :edit], "pencil") { edit(showpiece) }, Kit.action(Named[:cakes, :remove], "trash", destructive: true) { drop(showpiece) }]
      end

      private

      # Closes the large cakes first, since one sheet at a time covers a screen.
      def closing(&)
        presented_view_controller ? dismiss_view_controller_animated(true, completion: -> { yield }) : yield
      end
    end

    # A picture for each cake.
    class CakeGrid < C::NSObject
      adopt :UICollectionViewDataSource, :UICollectionViewDelegate

      def initialize(cakes, screen)
        super()
        @cakes = cakes
        @screen = screen
      end

      # The methods of both protocols start with collectionView:, so in Ruby they are one.
      def collection_view(list, number_of_items_in_section: nil, cell_for_item_at_index_path: nil, did_select_item_at_index_path: nil, context_menu_configuration_for_items_at_index_paths: nil, point: nil)
        return @cakes.size if number_of_items_in_section
        return @screen.show(did_select_item_at_index_path.item) if did_select_item_at_index_path
        return menu(context_menu_configuration_for_items_at_index_paths) if point

        cell = list.dequeue_reusable_cell_with_reuse_identifier("cake", for_index_path: cell_for_item_at_index_path)
        cell.content_view.subviews.each(&:remove_from_superview)
        Kit.fill(cell.content_view, CakeView.for(@cakes.fetch(cell_for_item_at_index_path.item).look), margin: 10.0)
        cell.is_accessibility_element = true
        cell.accessibility_label = @cakes.fetch(cell_for_item_at_index_path.item).words
        cell.accessibility_traits = C::UIAccessibilityTraitButton
        cell
      end

      private

      def menu(paths)
        path = paths.first_object if @screen.counter.at_work.may_change
        return unless path

        cake = @cakes.fetch(path.item)
        C::UIContextMenuConfiguration.configuration_with_identifier(nil, preview_provider: nil) { |_suggested| @screen.menu(cake) }
      end
    end
  end
end
