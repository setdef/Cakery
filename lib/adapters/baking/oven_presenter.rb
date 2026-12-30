# frozen_string_literal: true

require_relative "../../bakery/baking/output"
require_relative "../common/view_models"
require_relative "../orders/order_rows_presenter"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::Baking, or a ViewModels::OvenRoom, which has more.
    class OvenPresenter
      def initialize(shown) = @shown = shown

      # An Output::Baking.
      def baking(baking)
        @shown.title = "The Oven at #{Words.time(baking.now)}"
        @shown.racks = baking.racks.map { |batch| rack(batch) }
        @shown.next_out = baking.next_out&.then { |batch| rack(batch) }
        @shown.timer = @shown.next_out&.glance || "The oven is empty."
        @shown.takes = baking.takes
        @shown.ready = baking.takes.any?
        @shown.empty = ViewModels::Nothing.new(title: "The Oven Is Empty", text: @shown.ready ? "Drag a cake here, or put the next one in." : "")
        @shown.dials = baking.parts.map { |part| dial(part) }
        @shown.refusal = nil
      end

      # An Output::Oven.
      def oven(oven)
        baking(oven.baking)
        @shown.waiting = oven.waiting.map { |order| OrderRowsPresenter.new.row(order) }
        @shown.none_waits = ViewModels::Nothing.new(title: "No Cake Waits")
        @shown.there = oven.there
      end

      # A text that the oven can't bake by.
      def refused(text)
        @shown.refusal = "“#{text}” isn’t an amount that the oven can bake by."
      end

      private

      # In a glance, the minutes come first, since a narrow screen or large text cuts off the end.
      def rack(batch)
        order, left = batch.order, batch.left
        phase = batch.kind ? "#{batch.kind} #{degrees?(batch.kind) ? "to #{batch.amount} °F" : "for #{batch.amount} minutes"}" : ""
        ViewModels::RackRow.new(**OrderRowsPresenter.new.row(order).to_h, phase:, left: "#{left} min", progress: batch.progress, state: "#{phase}, #{left} minutes left",
                                glance: "#{left} min left, #{order.customer}", spoken: "The cake of #{order.customer} has #{left} minutes left")
      end

      def dial(part)
        degrees = degrees?(part.kind)
        unit = degrees ? "°F" : "minutes"
        ViewModels::OvenDial.new(name: part.kind, caption: degrees ? "Preheat to" : "#{part.kind} for", unit:, amount: part.amount.to_s, common: part.common.map(&:to_s), hint: "In #{unit}, or nothing to leave it out.",
                                 choices: part.offers.map { |amount| amount ? "#{amount}#{degrees ? ' °F' : ' min'}" : "None" }, choice: part.offers.index(part.amount) || 0)
      end

      def degrees?(kind) = kind == "Preheat"
    end
  end
end
