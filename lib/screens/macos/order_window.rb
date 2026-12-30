# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # An order in a window of its own, beside others: its cake, large, and all about it.
    class OrderWindow < OrderCommands
      ITEMS = ["zoom", Toolbar::SPACE, "share", Step::NSToolbarToggleInspectorItemIdentifier].freeze

      attr_reader :form, :cake

      # Without an `id`, the window is ready for whichever order `show` then gives it.
      def initialize(desk, office, id = nil)
        super(desk, office)
        @subject = OneOrder.new(desk)
        @cake = CakeView.showing(@subject)
        @form = OrderForm.new(@subject)
        @subject.watch { |what| refresh if what == :orders }
        show(id) if id
      end

      # Blocks that each make a part of the window, for who makes it ahead.
      def parts = [*form.first_parts, -> { window }]
      def window = @window || make_window

      def show(id)
        @desk.memory.window(window, "order")
        @subject.show(id)
        self
      end

      def id = @subject.id
      def at_hand = @subject.at_hand
      def paper = ticket_paper

      def zoom_in(_sender) = cake.zoom(1.25)
      def zoom_out(_sender) = cake.zoom(0.8)
      def zoom_to_fit(_sender) = cake.fit

      # What somebody still types on the cake counts.
      def window_will_close(_notification)
        window.make_first_responder(nil)
        @subject.close
        @office.closed(self)
      end

      private

      def make_window
        @toolbar = Toolbar.new(@desk.memory.toolbar("order"), ITEMS, more: %w[advance print export paid more]) { ticket&.text }
        @window = window = Build.window(CakeScroll.beside(cake, form), size: Step::CGSize[820, 560], toolbar: @toolbar.bar)
        window.autorecalculates_key_view_loop = true
        window.delegate = self
        # Several can be tabs of one window, as somebody has it in System Settings.
        window.tabbing_identifier = "orders"
        window
      end

      # An order that somebody undid taking is gone, and its window with it.
      def refresh
        shown = order or return window.close
        window.title = shown.customer
        window.subtitle = shown.state
      end
    end
  end
end
