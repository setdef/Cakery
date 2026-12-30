# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # A part of the selected order in a form.
    class Field < Entry
      # `show` gets the control and the form that `subject` has, and `change` the control and the controller of that.
      def initialize(subject, control, show:, change:)
        super(control, now: -> { subject.form }, show:, change: ->(changed) { subject.filling&.first&.then { |controller| change.call(changed, controller) } })
        # Until somebody selects an order.
        control.enabled = false
      end

      # An order that was canceled is there to read.
      def show(form)
        control.enabled = form&.editable || false
        refresh(form)
      end
    end
  end
end
