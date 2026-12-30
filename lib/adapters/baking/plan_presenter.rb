# frozen_string_literal: true

require_relative "../../bakery/baking/output"
require_relative "../common/nothing_presenter"
require_relative "../orders/order_rows_presenter"
require_relative "../orders/orders_presenter"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::DayPlan, the day that somebody chose, and the days around it.
    class PlanPresenter
      def initialize(shown) = @shown = shown

      # An Output::Plan.
      def plan(plan)
        day = plan.day
        @shown.date = day.date
        @shown.today = plan.today
        @shown.heading = "#{Words.day(day.date)}: #{OrdersPresenter.new.day(day)}"
        @shown.lines = plan.orders.map { |order, begins| ViewModels::DayRow.new(**OrderRowsPresenter.new.row(order).to_h, begins: begins.transform_values { |one| OrdersPresenter.new.begins(one) }) }
        @shown.tasks = plan.tasks
        @shown.there = plan.orders.map { |order, _| order.id }
        @shown.nothing = (nothing(plan) if plan.orders.empty?)
        @shown.cards = plan.days.map { |one| card(one) }
        @shown.movable = plan.may_change
        @shown.pickup = plan.pickup
      end

      private

      def nothing(plan)
        NothingPresenter.of("No Orders", "#{Words.day(plan.day.date)} has room for #{Words.tiers(plan.day.room)}.", acts: %i[new_order_on_day], may_change: plan.may_change, coming: plan.coming)
      end

      def card(day)
        tiers = Words.tiers(day.tiers)
        ViewModels::DayCard.new(name: day.date.strftime("%a %-d"), tiers:, ordered: day.tiers, room: day.room, tight_at: day.tight_at, spoken: "#{Words.day(day.date)}, #{tiers} of #{day.room}#{', full' if day.full}")
      end
    end
  end
end
