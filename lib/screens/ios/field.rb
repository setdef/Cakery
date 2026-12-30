# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "weakref"
require_relative "kit"

module Bakery
  module IOS
    # A row of an order's sheet: a control beside its title, and what it shows of an order.
    class Field
      attr_reader :cell, :control

      # `show` gets the order and the control, and gives what to write under the title.
      # The block gets the control when somebody changes it. A field that is `wide` has
      # the row to itself. One that `changes` nothing of the bakery's is there for somebody who may only
      # look too.
      def initialize(title, control, show:, event: C::UIControlEventValueChanged, wide: false, changes: true, &changed)
        @changes = changes
        @title = title
        @control = control
        @show = show
        @changed = changed
        Kit.on_change(control, event, &Field.telling(::WeakRef.new(self))) if changed
        control.accessibility_label = title
        @cell = C::UITableViewCell.alloc.init_with_style(C::UITableViewCellStyleDefault, reuse_identifier: nil)
        cell.selection_style = C::UITableViewCellSelectionStyleNone
        wide ? Kit.fill(cell.content_view, control, cell.content_view.layout_margins_guide) : beside
      end

      # Made here, and with a weak reference: whoever makes a field has the control at hand, so their block
      # holds that. UIKit would then keep both once the sheet is gone.
      def self.telling(field) = ->(action) { field.changed(action.sender) if field.weakref_alive? }

      def changed(control) = @changed.call(control)

      # The control while somebody types in it, or nil.
      def typing = (control if control.is_a?(C::UITextField) && control.editing?)

      # With `large` text, the control goes under its title.
      def show(order, large: false)
        note = @show.call(order, control)
        turn_off if @off
        @row&.axis = large ? C::UILayoutConstraintAxisVertical : C::UILayoutConstraintAxisHorizontal
        @row&.alignment = large ? C::UIStackViewAlignmentLeading : C::UIStackViewAlignmentCenter
        make_room if @row && control.is_a?(C::UIButton) && control.shows_menu_as_primary_action?
        control.text_alignment = large ? C::NSTextAlignmentNatural : C::NSTextAlignmentRight if @row && control.is_a?(C::UITextField)
        @title_label&.text = @title
        @note_label&.then do |label|
          label.text = note if note.is_a?(String)
          label.hidden = !note.is_a?(String)
        end
      end

      # The same to read, for somebody who may only look.
      def to_look_at = tap { @off = @changes }

      private

      # Beside its title, a choice gives way to that, and takes more lines. Under it, UIKit would make one
      # that gives way narrower than the row, and break a word that has room.
      def make_room
        control.set_content_compression_resistance_priority(@row.axis == C::UILayoutConstraintAxisVertical ? C::UILayoutPriorityDefaultHigh : C::UILayoutPriorityDefaultLow, for_axis: C::UILayoutConstraintAxisHorizontal)
      end

      # A stepper and a text field look the same when they are off.
      def turn_off
        return control.editable = false if control.is_a?(C::UITextView)

        control.enabled = false
        control.alpha = 0.4
      end

      def beside
        @title_label = Kit.label(@title)
        @note_label = Kit.label("", C::UIFontTextStyleSubheadline, color: C::UIColor.secondary_label_color)
        titles = Kit.stack([@title_label, @note_label], spacing: 2.0)
        # A field to type words in takes what its title leaves, and another control what it needs.
        typed = control.is_a?(C::UITextField) && control.keyboard_type == C::UIKeyboardTypeDefault
        (typed ? titles : control).set_content_hugging_priority(C::UILayoutPriorityRequired, for_axis: C::UILayoutConstraintAxisHorizontal)
        # Otherwise UIKit makes these narrower as it works out how high the row is, and the last line of a
        # long title has no room.
        control.set_content_compression_resistance_priority(C::UILayoutPriorityRequired, for_axis: C::UILayoutConstraintAxisHorizontal) if [C::UISwitch, C::UIStepper].any? { |kind| control.is_a?(kind) }
        @row = Kit.row([titles, control])
        Kit.fill(cell.content_view, @row, cell.content_view.layout_margins_guide)
      end
    end
  end
end
