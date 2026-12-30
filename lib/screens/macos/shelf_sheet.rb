# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # What came in for a shelf, what somebody counted there, or what was lost, with a number
    # to type for each thing that it comes in.
    class ShelfSheet < Step::NSObject
      attr_reader :sheet, :fields

      # `controller` hears of what somebody does here, and `form` is the ViewModels::ShelfForm that shows.
      def initialize(controller, form)
        super()
        @controller = controller
        @form = form
        controller.look
        @fields = form.fields.each_with_index.map { |shown, place| NumberField.numbered { enter(place) }.tap { |field| field.unit = shown.unit } }
        @summary = Build.label("")
        @sheet = Sheet.new(form.title, Build.column(ways, Build.form(form.fields.map(&:title).zip(fields).to_h), Build.width(@summary, 340), spacing: 16), done: "") { controller.write_down }
        show
      end

      def open_on(window) = sheet.open_on(window, fields.fetch(0))

      def choose_way(sender)
        @controller.choose(sender.selected_segment)
        show
      end

      private

      def ways
        Step::NSSegmentedControl.segmented_control_with_labels(@form.ways, tracking_mode: Step::NSSegmentSwitchTrackingSelectOne, target: self, action: :choose_way).tap do |ways|
          ways.selected_segment = @form.way
          ways.accessibility_label = Named[:pantry, :what_happened]
        end
      end

      def enter(place)
        @controller.type(place, fields.fetch(place).text)
        show
      end

      def show
        @summary.string_value = @form.summary
        sheet.ready(@form.complete, @form.done)
      end
    end
  end
end
