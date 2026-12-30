# frozen_string_literal: true

require_relative "../../bakery/baking/output"
require_relative "../cakes/looks_presenter"
require_relative "../orders/orders_presenter"
require_relative "../orders/view_models"
require_relative "../words"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::PlanSheet, the plan of a day on paper. The message for a cake to decorate has a line of its own, with the
    # cake.
    class PlanSheetPresenter
      def initialize(shown) = @shown = shown

      # An Output::PlanSheet.
      def sheet(sheet)
        head = ["Baking for #{Words.day(sheet.day.date)}", OrdersPresenter.new.day(sheet.day), ""].map { |text| ViewModels::PrintedLine.new(text) }
        @shown.title = "Baking #{sheet.day.date}"
        @shown.lines = [*head, *sheet.tasks.flat_map { |task| lines(task) }]
        @shown.text = ViewModels::PrintedLine.text(@shown.lines)
      end

      private

      def lines(task)
        look = task.order.look
        told = ViewModels::PrintedLine.new("#{task.done ? '[x]' : '[ ]'} #{Words.time(task.at)}  #{task.kind}: #{task.order.customer}, #{Words.tiers(look.tiers)}, #{look.flavors.join(' and ')}")
        task.kind == "Decorate" ? [told, *ViewModels::PrintedLine.of_message("    ", LooksPresenter.new.look(look))] : [told]
      end
    end
  end
end
