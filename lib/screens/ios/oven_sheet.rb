# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "screen"

module Bakery
  module IOS
    # The cake that is done next, above the tabs, wherever somebody is. It leads to the oven.
    class OvenGlance
      def initialize(counter, tabs)
        @counter = counter
        @tabs = tabs
        @controller, @shown = counter.house.baking
        @button = C::UIButton.button_with_configuration(C::UIButtonConfiguration.plain_button_configuration, primary_action: nil)
        Kit.on_change(@button, C::UIControlEventPrimaryActionTriggered, &OvenGlance.opening(counter))
        # The bar has one height, so it shows text of at most this size, as UIKit's bars do.
        @button.maximum_content_size_category = C::UIContentSizeCategoryAccessibilityMedium
        @content = C::UIView.new
        Kit.fill(@content, @button)
        @content.register_for_trait_changes([C::UITraitTabAccessoryEnvironment], with_handler: OvenGlance.following(counter))
      end

      # Made here, since UIKit keeps the button with its block.
      def self.opening(counter) = ->(_action) { counter.tabs.show_oven }
      def self.following(counter) = ->(_view, _before) { counter.tabs&.show_glance }

      def let_go = @button = @content = @tabs = @counter = @controller = @shown = nil

      # An iPhone held sideways has no room for it, and one held upright has better use for that while the
      # oven is empty. Today has a button there.
      def show
        @controller.look
        rack = @shown.next_out
        there = Kit.pad? || (rack && @tabs.trait_collection.vertical_size_class != C::UIUserInterfaceSizeClassCompact)
        return @tabs.bottom_accessory && @tabs.set_bottom_accessory(nil, animated: Kit.motion?) unless there

        empty = @shown.empty.title
        look = C::UIButtonConfiguration.plain_button_configuration
        look.image = Kit.symbol("oven")
        look.image_padding = 8.0
        look.title = rack ? glance_at(rack) : empty
        look.title_line_break_mode = C::NSLineBreakByTruncatingTail
        look.base_foreground_color = C::UIColor.label_color
        @button.configuration = look
        @button.accessibility_label = Named[:baking, :oven_with, rack ? rack.spoken : empty]
        put_up if @tabs.bottom_accessory.nil? || (Kit.pad? && narrow?)
      end

      private

      # Once somebody scrolls down, an iPhone has the bar between two buttons, with room for little but the
      # minutes.
      def glance_at(rack) = @content.trait_collection.tab_accessory_environment == C::UITabAccessoryEnvironmentInline ? rack.left : rack.glance

      # UIKit asks once how much room the bar takes, as it gets there, which an iPad gives it no more than
      # (iPadOS 27.2.1). So it has its text by then, and is put up again for a longer one.
      def put_up
        @tabs.set_bottom_accessory(C::UITabAccessory.alloc.init_with_content_view(@content), animated: Kit.motion? && @tabs.bottom_accessory.nil?)
      end

      def narrow? = @button.intrinsic_content_size.width > @button.bounds.size.width + 1
    end

    # What bakes, how far along it is, and how the next cake bakes.
    class OvenSheet < C::UITableViewController
      include Screen

      attr_accessor :actions

      # A sheet of half the height, which somebody can pull up.
      def self.for(counter, actions)
        sheet = alloc.init_with_style(C::UITableViewStyleInsetGrouped)
        sheet.counter = counter
        sheet.actions = actions
        bar = C::UINavigationController.alloc.init_with_root_view_controller(sheet)
        presentation = bar.sheet_presentation_controller
        presentation.detents = [C::UISheetPresentationControllerDetent.medium_detent, C::UISheetPresentationControllerDetent.large_detent]
        presentation.prefers_grabber_visible = true
        bar
      end

      def view_did_load
        super
        self.title = Named[:baking, :oven]
        navigation_item.right_bar_button_item = C::UIBarButtonItem.alloc.init_with_bar_button_system_item(C::UIBarButtonSystemItemClose, target: self, action: :close)
        @racks = Racks.new(counter, actions)
        table_view.data_source = @racks
        table_view.allows_selection = false
        refresh
      end

      def refresh(what = :oven) = what == :pantry ? nil : table_view.reload_data
      def close(_sender) = dismiss_view_controller_animated(true, completion: nil)
    end

    # The rows of the oven's sheet.
    class Racks < C::NSObject
      adopt :UITableViewDataSource

      def initialize(counter, actions)
        super()
        @counter = counter
        @actions = actions
        @controller, @shown = counter.house.baking
      end

      # UIKit asks this first as it reads the rows.
      def number_of_sections_in_table_view(_table)
        @controller.look
        2
      end

      # The other methods of the protocol start with tableView:, so in Ruby they are one.
      def table_view(_table, number_of_rows_in_section: nil, cell_for_row_at_index_path: nil, title_for_header_in_section: nil)
        baking = @shown.racks
        return [baking.size, 2][number_of_rows_in_section] if number_of_rows_in_section
        return [baking.empty? ? @shown.empty.title : Named[:baking, :baking], Named[:baking, :the_next_cake]][title_for_header_in_section] if title_for_header_in_section

        return batch(baking[cell_for_row_at_index_path.row]) if cell_for_row_at_index_path.section.zero?

        cell_for_row_at_index_path.row.zero? ? program : other_amount
      end

      private

      def batch(rack)
        content = C::UIListContentConfiguration.subtitle_cell_configuration
        content.text = rack.customer
        content.secondary_text = rack.state
        content.image = CakeView.image(rack.look, C::CGSize[44, 44])
        progress = C::UIProgressView.alloc.init_with_progress_view_style(C::UIProgressViewStyleDefault)
        progress.progress = rack.progress
        progress.accessibility_label = Named[:baking, :baked]
        row(Kit.stack([C::UIListContentView.alloc.init_with_configuration(content), progress]))
      end

      # Its degrees, and its minutes to bake and to cool.
      def program
        @wheels ||= Wheels.new(@controller, @shown)
        wheels = C::UIPickerView.new
        wheels.data_source = @wheels
        wheels.delegate = @wheels
        @wheels.show(wheels)
        titles = Kit.row(@shown.dials.map { |dial| wheel_title(dial.name) })
        titles.distribution = C::UIStackViewDistributionFillEqually
        wheels.user_interaction_enabled = @counter.at_work.may_change
        row(Kit.stack([titles, Kit.size(wheels, height: 130.0)], spacing: 0.0))
      end

      # UIKit's wheels have one size of text, and the room above one is as narrow at any size.
      def wheel_title(name)
        label = Kit.label(name, C::UIFontTextStyleSubheadline, color: C::UIColor.secondary_label_color)
        label.text_alignment = C::NSTextAlignmentCenter
        label.maximum_content_size_category = C::UIContentSizeCategoryAccessibilityMedium
        label
      end

      # The wheels have what is common. This takes any other number, or says why somebody can't turn them.
      def other_amount
        why_not = @counter.at_work.why_not and return row(Kit.label(why_not, C::UIFontTextStyleFootnote, color: C::UIColor.secondary_label_color))

        button = Kit.choosing
        button.set_title(Named[:baking, :another_amount], for_state: C::UIControlStateNormal)
        button.menu = amounts
        row(button)
      end

      # Made here, where the button isn't, since UIKit has the blocks of its menu.
      def amounts = Kit.menu("", @shown.dials.each_with_index.map { |dial, place| Kit.action(dial.name) { ask(place) } })

      def ask(place)
        dial = @shown.dials.fetch(place)
        Kit.ask_words(@counter.tabs.front, dial.caption, dial.hint) do |text|
          @controller.type(place, text)
          Kit.tell(@counter.tabs.front, Named[:baking, :not_yet], @shown.refusal) if @shown.refusal
        end
      end

      def row(view)
        cell = C::UITableViewCell.alloc.init_with_style(C::UITableViewCellStyleDefault, reuse_identifier: nil)
        Kit.fill(cell.content_view, view, cell.content_view.layout_margins_guide)
        cell
      end
    end

    # A wheel for each phase of the baking.
    class Wheels < C::NSObject
      adopt :UIPickerViewDataSource, :UIPickerViewDelegate, :UIPickerViewAccessibilityDelegate

      # `controller` hears of what somebody turns, and `shown` is the ViewModels::Baking, which has the dials.
      def initialize(controller, shown)
        super()
        @controller = controller
        @shown = shown
      end

      def show(picker)
        @shown.dials.each_with_index { |dial, wheel| picker.select_row(dial.choice, in_component: wheel, animated: false) }
      end

      def number_of_components_in_picker_view(_picker) = @shown.dials.size

      def picker_view(_picker, number_of_rows_in_component: nil, title_for_row: nil, accessibility_label_for_component: nil, did_select_row: nil, for_component: nil, in_component: nil)
        return @shown.dials[accessibility_label_for_component].name if accessibility_label_for_component
        return @shown.dials[number_of_rows_in_component].choices.size if number_of_rows_in_component

        wheel = for_component || in_component
        title_for_row ? @shown.dials[wheel].choices[title_for_row] : @controller.choose(wheel, did_select_row)
      end
    end
  end
end
