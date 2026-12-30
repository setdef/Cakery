# frozen_string_literal: true

require_relative "output"
require_relative "plan_day"
require_relative "../common/telling"

module Bakery
  # Somebody takes the plan of a day along, on paper or as a text.
  class PrintPlan
    # `plan` is a PlanDay, and `output` answers `sheet` with an Output::PlanSheet.
    def initialize(plan, output)
      @plan = plan
      @output = output
    end

    def look = @output.sheet(Output::PlanSheet.new(day: @plan.told, tasks: @plan.day.tasks.map { |task| Output::PlanTask.new(task.kind, task.at, task.done?, Telling.order(task.order)) }))
  end
end
