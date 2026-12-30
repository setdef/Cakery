# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # A day, which shows how full it is.
    class DayItem < Step::NSCollectionViewItem
      def load_view
        @name = Build.label("")
        @name.font = Step::NSFont.bold_system_font_of_size(13)
        @tiers = Build.label("")
        @level = Build.width(Meter.new, 62)
        @level.level_indicator_style = Step::NSLevelIndicatorStyleContinuousCapacity
        @box = Step::NSBox.new
        @box.box_type = Step::NSBoxCustom
        @box.title_position = Step::NSNoTitle
        @box.corner_radius = 8
        @box.content_view = Build.fill(Step::NSView.new, Build.column(@name, @tiers, @level, spacing: 6), margin: 8)
        self.view = Build.fill(Step::NSView.new, @box)
        view.accessibility_element = true
        view.accessibility_role = Step::NSAccessibilityButtonRole
        # Its label says what these say, and VoiceOver would stop at each.
        view.accessibility_children = []
        show_selection
      end

      def show(day)
        @name.string_value = day.name
        @tiers.string_value = day.tiers
        @level.max_value = day.room
        @level.warning_value = day.tight_at
        @level.critical_value = day.room
        @level.integer_value = day.ordered
        view.accessibility_label = day.spoken
      end

      def set_selected(selected)
        super
        show_selection
      end

      # While an order is over it.
      def set_highlight_state(state)
        super
        show_selection
      end

      private

      def show_selection
        chosen = selected? || highlight_state == Step::NSCollectionViewItemHighlightAsDropTarget
        @box.fill_color = chosen ? Step::NSColor.selected_content_background_color.color_with_alpha_component(0.2) : Step::NSColor.control_background_color
        @box.border_color = chosen ? Step::NSColor.control_accent_color : Step::NSColor.separator_color
      end
    end

    # The week's baking: how full each day is, and what there is to do on the one chosen. An
    # order that is dropped on a day is picked up then.
    class Week < Step::NSViewController
      adopt :NSCollectionViewDataSource, :NSCollectionViewDelegate

      DAYS = 7

      attr_reader :table, :days

      def initialize(desk)
        @desk = desk
        @controller, @shown = desk.house.plan
        @controller.look
        @first = @shown.today
        super()
      end

      def load_view
        @title = Build.title("")
        @days = day_strip
        @table = OrderTable.showing(@desk, [*MacOS.columns("customer", "cake"), *task_columns]) { @shown.lines }
        table.accessibility_label = Named[:baking, :what_to_bake_that_day]
        @desk.memory.table(table, "week")
        table.when_empty { @shown.nothing }
        strip = Build.height(Build.scroll(days), 82)
        strip.has_vertical_scroller = false
        self.view = Build.fill(Step::NSView.new, Build.column(Build.row(@title, Build.space, way), strip, table.surface, spacing: 14), margin: 16)
        @desk.watch_from(self) { |what| what == :selection ? table.choose_again : (refresh if what == :orders) }
        refresh
      end

      def lists?(id)
        look
        @shown.there.include?(id)
      end

      # Goes a week back or on, or to today.
      def go(sender)
        @first = sender.selected_segment == 1 ? @shown.today : @first + (DAYS * (sender.selected_segment - 1))
        choose(@first)
      end

      def collection_view(collection, number_of_items_in_section: nil, item_for_represented_object_at_index_path: nil, did_select_items_at_index_paths: nil,
                          validate_drop: nil, proposed_index_path: nil, accept_drop: nil, index_path: nil, drop_operation: nil)
        return DAYS if number_of_items_in_section
        return choose(@first + did_select_items_at_index_paths.any_object.item) if did_select_items_at_index_paths
        return drop_on(proposed_index_path[0], validate_drop, drop_operation) if validate_drop
        return drop(Carrying.order(accept_drop), @first + index_path.item) if accept_drop

        path = item_for_represented_object_at_index_path
        collection.make_item_with_identifier("day", for_index_path: path).tap { |item| item.show(@shown.cards.fetch(path.item)) }
      end

      private

      # When each part of the work on an order begins.
      def task_columns = @shown.tasks.map { |task| Column.new(task, task, 100, ->(line) { line.begins.fetch(task) }) }

      def day_strip
        layout = Step::NSCollectionViewFlowLayout.new
        layout.item_size = Step::CGSize[80, 78]
        layout.minimum_interitem_spacing = 6
        Step::NSCollectionView.alloc.init_with_frame(Step::CGRect[0, 0, 700, 90]).tap do |strip|
          strip.collection_view_layout = layout
          strip.selectable = true
          strip.allows_empty_selection = false
          strip.background_colors = [Step::NSColor.clear_color]
          strip.register_class(DayItem, for_item_with_identifier: "day")
          strip.register_for_dragged_types([Carrying::ORDER])
          strip.menu = Menus.context(Menus.presenter.day)
          strip.accessibility_label = Named[:baking, :days]
          strip.data_source = self
          strip.delegate = self
        end
      end

      # The way from week to week.
      def way
        symbols = { "chevron.left" => Named[:baking, :previous_week], "calendar" => Named[:baking, :today], "chevron.right" => Named[:baking, :next_week] }
        images = symbols.map { |symbol, meaning| Build.symbol(symbol, meaning) }
        Step::NSSegmentedControl.segmented_control_with_images(images, tracking_mode: Step::NSSegmentSwitchTrackingMomentary, target: self, action: :go).tap do |control|
          symbols.each_value.with_index { |meaning, segment| control.set_tool_tip(meaning, for_segment: segment) }
        end
      end

      # Only onto a day, and not between two.
      def drop_on(_path, dragging, operation)
        operation[0] = Step::NSCollectionViewDropOn
        @shown.movable && Carrying.order(dragging) ? Step::NSDragOperationMove : Step::NSDragOperationNone
      end

      def drop(id, date)
        @controller.move(id, date) if id
        true
      end

      def choose(date)
        @controller.choose(date)
        refresh
        @desk.look_again
      end

      def look = @controller.look((0...DAYS).map { |day| @first + day })

      def refresh
        look
        @title.string_value = @shown.heading
        days.reload_data
        chosen = (@shown.date - @first).to_i
        days.selection_index_paths = Step::NSSet.set_with_object(Step::NSIndexPath.index_path_for_item(chosen, in_section: 0)) if (0...DAYS).cover?(chosen)
        table.refresh
      end
    end
  end
end
