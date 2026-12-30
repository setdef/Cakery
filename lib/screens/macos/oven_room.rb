# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # The oven, and the cakes that wait for it. An order that is dropped on the oven goes in.
    class OvenRoom < Step::NSViewController
      attr_reader :baking, :waiting, :program

      # The block puts the cake of an order into the oven, by the order's id.
      def initialize(desk, &put_in)
        @desk = desk
        @put_in = put_in
        @controller, @shown = desk.house.oven
        super()
      end

      def load_view
        @controller.look
        @clock = Build.title("")
        @baking = OrderTable.showing(@desk, [*MacOS.columns("customer", "cake"), *oven_columns]) { @shown.racks }
        @waiting = OrderTable.showing(@desk, MacOS.columns("customer", "cake", "pickup")) { @shown.waiting }
        baking.accessibility_label = Named[:baking, :in_the_oven]
        waiting.accessibility_label = Named[:baking, :waiting_for_the_oven]
        baking.when_empty { @shown.empty }
        waiting.when_empty { @shown.none_waits }
        baking.when_dropped(->(id) { @shown.takes.include?(id) }) { |id| @put_in.call(id) }
        @next = Build.button(Named[:baking, :put_next_cake_in], nil, "putNextCakeIn:")
        @program = OvenDials.new(@controller, @shown)
        parts = [@clock, Build.height(baking.surface, 130), Build.title(Named[:baking, :the_next_cake]), program.view, Build.row(Build.title(Named[:baking, :waiting]), Build.space, @next), waiting.surface]
        self.view = Build.fill(Step::NSView.new, Build.column(*parts, spacing: 14), margin: 16)
        @desk.watch_from(self) do |what|
          case what
          when :selection then [baking, waiting].each(&:choose_again)
          when :orders, :oven then refresh(what)
          end
        end
        refresh(:orders)
      end

      def lists?(id)
        @controller.look
        @shown.there.include?(id)
      end

      private

      # What the oven does with a cake, and how far it is.
      def oven_columns
        [Column.new("phase", Named[:baking, :now], 160, ->(rack) { rack.phase }, 140), Column.new("progress", Named[:baking, :progress], 120, ->(rack) { Drawn.new(rack.progress, -> { bar(rack.progress) }) }),
         Column.new("left", Named[:baking, :left], 60, ->(rack) { rack.left }, 56)]
      end

      def bar(progress)
        Step::NSProgressIndicator.new.tap do |bar|
          bar.indeterminate = false
          bar.max_value = 1
          bar.double_value = progress
        end
      end

      def refresh(what)
        @controller.look
        @clock.string_value = @shown.title
        @next.enabled = @shown.ready
        baking.refresh
        program.refresh(enabled: @desk.at_work.may_change)
        waiting.refresh unless what == :oven
      end
    end
  end
end
