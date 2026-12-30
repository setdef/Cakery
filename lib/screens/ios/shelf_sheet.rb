# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "field"
require_relative "form_screen"
require_relative "line_above_keys"

module Bakery
  module IOS
    # What came in for a shelf, what somebody counted there, or what was lost, in the bags
    # and the dozens that it comes in. It shows what the shelf will have before anybody
    # writes that down.
    class ShelfSheet < C::UITableViewController
      # `takers` gives the screen of the orders that take from the shelf.
      attr_accessor :controller, :form, :help, :takers

      # `controller` hears of what somebody does here, `form` is the ViewModels::ShelfForm that shows, and `help` a Helping, or nil.
      def self.for(controller, form, help = nil, takers: nil)
        sheet = alloc.init_with_style(C::UITableViewStyleInsetGrouped)
        sheet.controller = controller
        sheet.form = form
        sheet.help = help
        sheet.takers = takers
        bar = ShelfPages.alloc.init_with_root_view_controller(sheet)
        bar.sheet_presentation_controller.detents = [C::UISheetPresentationControllerDetent.medium_detent, C::UISheetPresentationControllerDetent.large_detent]
        bar
      end

      def view_did_load
        super
        controller.look
        self.title = form.title
        navigation_item.left_bar_button_items = [C::UIBarButtonItem.alloc.init_with_bar_button_system_item(C::UIBarButtonSystemItemCancel, target: self, action: :cancel), *Kit.help_button(help)]
        @done = C::UIBarButtonItem.alloc.init_with_bar_button_system_item(C::UIBarButtonSystemItemDone, target: self, action: :done)
        navigation_item.right_bar_button_item = @done
        table_view.keyboard_dismiss_mode = C::UIScrollViewKeyboardDismissModeInteractive
        @amounts = ShelfAmounts.new(self)
        table_view.data_source = @amounts
        table_view.delegate = @amounts
        register_for_trait_changes([C::UITraitVerticalSizeClass], with_action: :show)
        show
      end

      # The shelf can have changed while somebody was at its orders.
      def view_will_appear(animated)
        super
        show
      end

      def view_did_appear(animated)
        super
        @amounts.begin
      end

      # Lets go of the fields, once the sheet is gone.
      def let_go_of_fields = @amounts.let_go

      def show
        controller.look
        @done.enabled = form.complete
        # What somebody typed stays, also while the orders are over the fields.
        self.modal_in_presentation = navigation_controller.modal_in_presentation = form.begun
        @amounts.say(table_view)
      end

      def done(_sender)
        controller.write_down
        dismiss_view_controller_animated(true, completion: nil)
      end

      def cancel(_sender) = dismiss_view_controller_animated(true, completion: nil)

      # To the orders, in the sheet, so that the fields are as they were once somebody comes back.
      def show_takers
        view.end_editing(true)
        sheet = navigation_controller.sheet_presentation_controller
        sheet.animate_changes { sheet.selected_detent_identifier = C::UISheetPresentationControllerDetentIdentifierLarge }
        navigation_controller.push_view_controller(takers.call, animated: true)
      end
    end

    # The sheet's pages. A sheet that goes while another page covers the fields tells only these.
    class ShelfPages < C::UINavigationController
      def view_did_disappear(animated)
        super
        view_controllers.first_object.let_go_of_fields if being_dismissed?
      end
    end

    # A number to type for each package, and one for what is loose.
    class ShelfAmounts < C::NSObject
      adopt :UITableViewDataSource, :UITableViewDelegate

      # What a field shows of an order.
      NOTHING = ->(_order, _control) {}

      def initialize(sheet)
        super()
        @sheet = sheet
        @controller = sheet.controller
        @form = sheet.form
        @orders = sheet.takers && Link.new(Named[:pantry, :orders_that_take_it], leads: true, changes: false) { sheet.show_takers }
        @line = LineAboveKeys.new(sheet.table_view, C::UIFontTextStyleHeadline,
                                  largest: C::UIContentSizeCategoryAccessibilityMedium, sideways: C::UIContentSizeCategoryExtraExtraExtraLarge)
        @numbers = @form.fields.each_with_index.map { |shown, place| number_field(shown, place) }
        @fields = [Field.new(Named[:pantry, :what_happened], ways, show: NOTHING, wide: true),
                   *@numbers.zip(@form.fields).map { |control, shown| Field.new(shown.title, control, show: NOTHING).tap { |field| field.show(nil) } }]
      end

      # The first field has the keys as the sheet opens, and not again as somebody comes back to it.
      def begin
        @numbers.first.become_first_responder unless @begun
        @begun = true
      end

      # What the shelf will have stands in one place: above the keys while somebody types, and under
      # the fields otherwise.
      def say(table)
        @line.say(@form.summary)
        table.footer_view_for_section(sections.index(@fields))&.then do |footer|
          write_in(footer)
          Kit.fit_rows(table) if table.window
        end
      end

      def let_go
        @fields = []
        @numbers = []
        @sheet = @line = @orders = nil
      end

      def number_of_sections_in_table_view(_table) = sections.size

      # The other methods of both protocols start with tableView:, so in Ruby they are one.
      def table_view(table, number_of_rows_in_section: nil, cell_for_row_at_index_path: nil, view_for_footer_in_section: nil, did_select_row_at_index_path: nil)
        return sections[number_of_rows_in_section].size if number_of_rows_in_section
        return sections[cell_for_row_at_index_path.section][cell_for_row_at_index_path.row].cell if cell_for_row_at_index_path

        if did_select_row_at_index_path
          table.deselect_row_at_index_path(did_select_row_at_index_path, animated: true)
          return sections[did_select_row_at_index_path.section][did_select_row_at_index_path.row].then { |row| row.follow if row.is_a?(Link) }
        end
        write_in(C::UITableViewHeaderFooterView.alloc.init_with_reuse_identifier(nil)) if sections[view_for_footer_in_section] == @fields && @sheet
      end

      private

      # The way to the orders is first, since the keys cover the foot of the sheet.
      def sections = [*([[@orders]] if @orders), @fields]

      def ways
        ways = C::UISegmentedControl.alloc.init_with_items(@form.ways)
        ways.selected_segment_index = @form.way
        follow(ways, choosing_a_way)
      end

      # A block holds the variables of the method that made it, so these aren't made where a control or the
      # sheet is one.
      def choosing_a_way = ->(control) { @controller.choose(control.selected_segment_index) }
      def typing(place) = ->(control) { @controller.type(place, control.text) }

      def number_field(shown, place)
        field = shown.whole ? Kit.number_field(C::UIKeyboardTypeDecimalPad) : Kit.number_field(unit: shown.unit)
        field.font = C::UIFont.preferred_font_for_text_style(C::UIFontTextStyleTitle2)
        @line.under(field)
        [C::UIControlEventEditingDidBegin, C::UIControlEventEditingDidEnd].each { |event| Kit.on_change(field, event, &moving_the_line) }
        follow(field, typing(place), C::UIControlEventEditingChanged)
      end

      # A turn later, since one field gives up the keys before the next has them.
      def moving_the_line = ->(_action) { C.on_main_async { @sheet&.show } }

      # Has the entry hear of what somebody did, and the sheet show what became of it.
      def follow(control, change, event = C::UIControlEventValueChanged) = Kit.on_change(control, event, &telling(change))

      def telling(change)
        lambda do |action|
          change.call(action.sender)
          @sheet.show
        end
      end

      def write_in(footer)
        content = C::UIListContentConfiguration.grouped_footer_configuration
        content.text = (@form.summary unless @numbers.any?(&:editing?))
        content.text_properties.font = C::UIFont.preferred_font_for_text_style(C::UIFontTextStyleHeadline)
        content.text_properties.color = C::UIColor.label_color
        footer.content_configuration = content
        footer
      end
    end
  end
end
