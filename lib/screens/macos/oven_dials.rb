# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # What the next cake goes through in the oven, with a field for each part, which offers
    # what is common and takes any other number. An empty one leaves its part out.
    class OvenDials
      attr_reader :view, :fields

      # `controller` hears of what somebody types, and `shown` is the ViewModels::OvenRoom, which has the dials.
      def initialize(controller, shown)
        @controller = controller
        @shown = shown
        @fields = shown.dials.each_with_index.to_h { |dial, place| [dial.name, field(dial, place)] }
        rows = shown.dials.map { |dial| Build.row(Build.label(dial.caption), fields.fetch(dial.name).control, Build.label(dial.unit), spacing: 6) }
        @view = Build.row(*rows, Build.space, spacing: 18)
      end

      def refresh(enabled: true)
        fields.each_value do |field|
          field.enabled = enabled
          field.refresh
        end
      end

      private

      def field(dial, place)
        choice = Choice.of(dial.common, width: 70, says: dial.name)
        Entry.new(choice, now: -> { @shown.dials[place] }, show: ->(control, now) { control.string_value = now.amount }, change: ->(control) { type(place, control.text) })
      end

      def type(place, text)
        @controller.type(place, text)
        Step.ns_beep if @shown.refusal
      end
    end
  end
end
