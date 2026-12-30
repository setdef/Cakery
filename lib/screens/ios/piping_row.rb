# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "weakref"
require_relative "cake_view"
require_relative "steppers"

module Bakery
  module IOS
    # The row of an order's sheet where somebody chooses how elaborate the piping is, with the cake and
    # the price beside the choice. A slider takes them through the steps, and a stepper does without a
    # drag. It takes the place of a Field.
    class PipingRow
      attr_reader :cell, :slider, :stepper

      # How high the picture of the cake is, on a screen as high as it is wide or higher, and on one
      # that is lower.
      TALL = 140.0
      LOW = 80.0

      # The block gets the step that somebody chose. `screen` says how high the screen is.
      def initialize(draft, screen, &chosen)
        @screen = screen
        @picture = CakeView.for(draft.look)
        @slider = C::UISlider.new
        @slider.maximum_value = draft.most_piping
        @slider.track_configuration = C::UISliderTrackConfiguration.configuration_with_number_of_ticks(draft.most_piping + 1)
        @slider.accessibility_label = Named[:cakes, :piping]
        @stepper = Steppers.take(0, draft.most_piping)
        @stepper.accessibility_label = Named[:cakes, :piping_one_step]
        @chosen = chosen
        [@slider, @stepper].each { |control| Kit.on_change(control, &PipingRow.telling(::WeakRef.new(self))) }
        lay_out
      end

      # Made here, since a block made as the row is would hold the controls that have it. The reference is
      # weak, as that to a Field is, since the block that somebody gives leads to all of the sheet.
      def self.telling(row) = ->(action) { row.chosen(action.sender.value.round) if row.weakref_alive? }

      def chosen(piping) = @chosen.call(piping)

      def show(draft, large: false)
        @picture.show(draft.look)
        @high.constant = @screen.trait_collection.vertical_size_class == C::UIUserInterfaceSizeClassCompact ? LOW : TALL
        @slider.value = @stepper.value = draft.piping
        @slider.accessibility_value = draft.piping_in_words
        @words.text = draft.piping_and_price
        # With large text, the stepper goes under the slider, which then has the width to itself.
        @controls.axis = large ? C::UILayoutConstraintAxisVertical : C::UILayoutConstraintAxisHorizontal
        @controls.alignment = large ? C::UIStackViewAlignmentFill : C::UIStackViewAlignmentCenter
      end

      private

      def lay_out
        @words = Kit.label("", C::UIFontTextStyleSubheadline, color: C::UIColor.secondary_label_color)
        @controls = Kit.row([@slider, @stepper], spacing: 16.0)
        rows = Kit.stack([Kit.label(Named[:cakes, :piping]), @words, @picture, @controls])
        @high = @picture.height_anchor.constraint_equal_to_constant(TALL)
        # A cell has no height of its own while UIKit measures it.
        @high.priority = C::UILayoutPriorityDefaultHigh
        @high.active = true
        @cell = C::UITableViewCell.alloc.init_with_style(C::UITableViewCellStyleDefault, reuse_identifier: nil)
        @cell.selection_style = C::UITableViewCellSelectionStyleNone
        Kit.fill(@cell.content_view, rows, @cell.content_view.layout_margins_guide)
      end
    end
  end
end
