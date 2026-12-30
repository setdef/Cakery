# frozen_string_literal: true

require_relative "output"
require_relative "plan_day"
require_relative "../common/telling"

module Bakery
  # Somebody looks at the day that they plan, and at some days around it.
  class SeePlan
    # `plan` is a PlanDay. `coming` says whether more of the bakery is on its way from another device, and `output` answers
    # _PlanOutput.
    def initialize(plan, coming:, output:)
      @plan = plan
      @coming = coming
      @output = output
    end

    # `days` has the dates of these.
    def look(days = [])
      orders = @plan.day.orders.map { |order| [Telling.order(order), @plan.tasks.to_h { |kind| [kind, @plan.begins(order, kind)] }] } #: Array[[Output::Order, Hash[String, Output::Begins]]]
      @output.plan(Output::Plan.new(day: @plan.told, today: @plan.today, pickup: @plan.pickup, orders:, tasks: @plan.tasks, days: days.map { |date| @plan.told(date) }, may_change: @plan.may_change?, coming: @coming.call))
    end
  end
end
