# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # What stands beside a list, about the thing that is selected there, with buttons for what
    # somebody does with it most. When nothing is selected, it says so. An order has a form
    # there instead (OrderForm).
    class Card < Step::NSViewController
      WIDTH = 300
      # The room for the captions.
      CAPTIONS = 110

      # `nothing` is what it says when nothing is selected. `acts` has the action of each
      # button by its title, which `target` answers.
      def self.saying(nothing, target, acts) = new.tap { |card| card.set_up(nothing, target, acts) }

      def set_up(nothing, target, acts)
        @nothing = nothing
        @target = target
        @buttons = acts.map { |title, action| Build.button(title, target, action) }
      end

      def load_view
        @parts = Build.column(spacing: 12)
        page = TopDown.new
        page.translates_autoresizing_mask_into_constraints = false
        Build.fill(page, @parts, margin: 14)
        scroll = Build.scroll(page)
        page.width_anchor.constraint_equal_to_anchor(scroll.content_view.width_anchor, multiplier: 1).active = true
        self.view = Build.fill(Step::NSView.new, scroll)
        view.width_anchor.constraint_greater_than_or_equal_to_constant(WIDTH).active = true
        show(nil)
      end

      # Shows an About, or with nil that nothing is selected.
      def show(about)
        view
        return if about && about == @about

        @about = about
        @parts.arranged_subviews.to_a.each(&:remove_from_superview)
        (about ? parts(about) : [Build.title(@nothing)]).each { |part| @parts.add_arranged_subview(part) }
      end

      private

      def parts(about)
        @buttons.each { |button| button.enabled = @target.validate_user_interface_item(button) }
        head = Build.column(*[Build.title(about.title), (Build.note(about.note) unless about.note.empty?)].compact, spacing: 2)
        [head, (Build.row(*@buttons) if @buttons.any?), (facts(about.facts) if about.facts.any?), *about.lists.map { |title, lines| list(title, lines) }].compact
      end

      def facts(texts)
        rows = texts.map { |caption, text| [Build.note("#{caption}:"), Build.explanation(text, WIDTH - 28 - CAPTIONS)] }
        Step::NSGridView.grid_view_with_views(rows).tap do |grid|
          grid.row_spacing = 6
          grid.row_alignment = Numbers::NSGridRowAlignmentFirstBaseline
          grid.column_at_index(0).x_placement = Numbers::NSGridCellPlacementTrailing
          grid.column_at_index(0).width = CAPTIONS - grid.column_spacing
        end
      end

      def list(title, lines)
        heading = Build.label(title).tap { |label| label.font = Step::NSFont.bold_system_font_of_size(13) }
        Build.column(heading, *lines.map { |line| Build.explanation(line, WIDTH - 28) }, spacing: 4)
      end
    end

    # The inspector: the form of the selected order, or the card of the room that shows. It has
    # the view of one at a time, so that it is as wide as that one asks. In a tab view it took
    # all the width that it may, and left the lists too little.
    class Inspector < Step::NSViewController
      # A form or a card as the part of a window that somebody can hide.
      def self.item(controller)
        Step::NSSplitViewItem.inspector_with_view_controller(controller).tap do |item|
          item.minimum_thickness = Card::WIDTH + 28
          item.maximum_thickness = 420
        end
      end

      def self.with(form, rooms) = new.tap { |inspector| inspector.set_up(form, rooms) }

      # What shows.
      attr_reader :shown

      def set_up(form, rooms)
        # The card of each room that has one. The form is for every other room.
        @cards = rooms.select { |_, room| room.respond_to?(:card) }.transform_values(&:card)
        @form = form
        [form, *@cards.values].each { |one| add_child_view_controller(one) }
      end

      def load_view = self.view = Step::NSView.new

      # Shows what stands beside a room, by the room's name.
      def stand_beside(name)
        card = @cards.fetch(name, @form)
        return if card == shown

        shown&.view&.remove_from_superview
        @shown = card
        Build.cover(view, card.view)
      end
    end
  end
end
