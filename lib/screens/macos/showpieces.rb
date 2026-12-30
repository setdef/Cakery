# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # A cake in the collection, with its name under it.
    class ShowpieceItem < Step::NSCollectionViewItem
      attr_reader :portrait

      def load_view
        @portrait = CakePortrait.new
        @name = Build.label("")
        self.view = Step::NSView.new
        Build.fill(view, Build.column(Build.height(Build.width(portrait, 150), 150), @name), margin: 8)
        view.wants_layer = true
        view.layer&.corner_radius = 10
      end

      def show(showpiece)
        portrait.cake = showpiece.look
        @name.string_value = showpiece.words
      end

      def set_selected(selected)
        super
        view.layer&.background_color = (selected ? Step::NSColor.selected_content_background_color.color_with_alpha_component(0.25) : Step::NSColor.clear_color).cg_color
      end

      def mouse_down(event)
        super
        collection_view&.window&.first_responder&.try_to_perform("showOneCake:", with: self) if event.click_count == 2
      end
    end

    # The cakes that the bakery is proud of, all together, or one at a time and large.
    class Showpieces < Step::NSViewController
      adopt :NSCollectionViewDataSource, :NSCollectionViewDelegate, :NSUserInterfaceValidations

      # `ideas` are the cakes that show.
      attr_reader :collection, :one, :card, :sheet, :ideas

      def initialize(desk, office)
        @desk = desk
        @office = office
        @controller, @shown = desk.house.showpieces
        @card = Card.saying(Named[:cakes, :no_showpiece_selected], self, { Named[:cakes, :order_this_cake] => "orderThisCake:", Named[:cakes, :edit] => "editShowpiece:" })
        @ideas = []
        super()
      end

      def load_view
        @collection = grid
        @all = Build.fill(Step::NSView.new, Build.scroll(collection))
        @nothing = Nothing.new
        Build.center(@all, @nothing.view)
        @one = OneCake.new(self, @desk.house.scenery)
        one.view.hidden = true
        self.view = Step::NSView.new
        Build.fill(view, @all)
        Build.cover(view, one.view)
        @desk.watch_from(self) { |what| refresh if what == :orders }
        refresh
      end

      def collection_view(collection, number_of_items_in_section: nil, item_for_represented_object_at_index_path: nil, pasteboard_writer_for_item_at_index_path: nil, did_select_items_at_index_paths: nil, did_deselect_items_at_index_paths: nil)
        return ideas.size if number_of_items_in_section
        return show_card if did_select_items_at_index_paths || did_deselect_items_at_index_paths

        path = pasteboard_writer_for_item_at_index_path
        return Carrying.pick_up_cake(ideas.fetch(path.item).id) if path

        path = item_for_represented_object_at_index_path
        collection.make_item_with_identifier("cake", for_index_path: path).tap { |item| item.show(ideas.fetch(path.item)) }
      end

      # The one that somebody looks at, or has selected, or nil.
      def idea = one.view.hidden? ? collection.selection_index_paths.any_object&.then { |path| ideas[path.item] } : ideas[one.index]

      def show_one_cake(_sender) = show_one(ideas.index(idea) || 0)
      # With the one selected that somebody looked at last.
      def show_all_cakes(_sender) = idea&.then { |idea| choose(idea.id) }
      def order_this_cake(_sender) = idea&.then { |idea| @office.fill_in(showpiece: idea.id) }
      def new_showpiece(_sender) = fill_in
      def edit_showpiece(_sender) = idea&.then { |idea| fill_in(idea.id) }
      # Nobody asks whether to, since Undo takes it back.
      def drop_showpiece(_sender) = idea&.then { |idea| @controller.drop(idea.id) }

      # Opens a sheet for a cake to show, by its id or for a new one, perhaps like that of an order.
      def fill_in(id = nil, like: nil)
        missing = (@office.missing_for_draft(like:) unless id) and return @office.ask_for_flavor(missing) { fill_in }

        @sheet = ShowpieceSheet.new(@desk.house.showpiece(id, like:)) { |id| choose(id) }
        sheet.open_on(view.window) if view.window
      end

      def show_one(index)
        one.show(index)
        show(all: false)
      end

      # Once somebody selects a cake, or goes on to the next large one.
      def show_card
        card.show(look.card)
        one.allow(self)
      end

      def validate_user_interface_item(item) = @desk.allows?(item.action) && (item.action == "newShowpiece:" || !idea.nil?)

      # Selects a cake by its id.
      def choose(id)
        place = ideas.index { |idea| idea.id == id } or return
        show(all: true)
        collection.selection_index_paths = Step::NSSet.set_with_object(Step::NSIndexPath.index_path_for_item(place, in_section: 0))
        show_card
      end

      private

      def grid
        Step::NSCollectionView.new.tap do |collection|
          layout = Step::NSCollectionViewFlowLayout.new
          layout.item_size = Step::CGSize[170, 195]
          layout.section_inset = Step::NSEdgeInsets[16, 16, 16, 16]
          collection.collection_view_layout = layout
          collection.selectable = true
          collection.register_class(ShowpieceItem, for_item_with_identifier: "cake")
          collection.data_source = self
          collection.set_dragging_source_operation_mask(Step::NSDragOperationCopy, for_local: true)
          collection.delegate = self
          collection.menu = Menus.context(Menus.presenter.showpiece)
          collection.accessibility_label = Named[:cakes, :showpieces]
        end
      end

      # What shows now, with the selected cake.
      def look
        @controller.look(idea&.id)
        @shown
      end

      # Orders change more often than these cakes, which nothing here needs then.
      def refresh
        now = look.cakes
        return show_card if now == ideas && ideas.any?

        before = idea&.id
        @ideas = now
        one.cakes = ideas.map(&:look)
        collection.reload_data
        @nothing.say(@shown.nothing)
        show(all: true) if ideas.empty?
        choose(before) if before && one.view.hidden?
        show_card
      end

      def show(all:)
        @all.hidden = !all
        one.view.hidden = all
        # Otherwise AppKit puts the keyboard into the search field, as what had it goes.
        view.window&.make_first_responder(all ? collection : one.view)
        show_card
      end
    end
  end
end
