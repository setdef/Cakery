# frozen_string_literal: true

require_relative "../../bakery/baking/output"
require_relative "../common/nothing_presenter"
require_relative "../common/view_models"
require_relative "../orders/order_rows_presenter"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::Today, what comes next today.
    class TodayPresenter
      # What there is to do for the orders at each stage, by the name of that.
      STEPS = { "Ready" => "Ready", "Decorating" => "To Decorate", "Baking" => "In the Oven", "Ordered" => "To Bake" }.freeze

      # `sharing` presents the News of how the bakery is shared.
      def initialize(shown, sharing)
        @shown = shown
        @sharing = sharing
      end

      # An Output::Today.
      def today(today)
        @shown.note = today.headline ? @sharing.present(today.headline).title : "#{Words.day(today.now)}#{', only to look at' unless today.may_change}"
        @shown.steps = steps(today.stages)
        @shown.nothing = (nothing(today) if today.stages.empty?)
      end

      private

      # A stage of a later version of the app can have the name of a step.
      def steps(stages)
        steps = {} #: Hash[String, Array[ViewModels::OrderRow]]
        stages.each do |stage, orders|
          name = STEPS.fetch(stage, stage)
          steps[name] = [*steps[name], *orders.map { |order| OrderRowsPresenter.new.row(order) }]
        end
        steps
      end

      # While the bakery is on its way, there is the News of that.
      def nothing(today)
        arriving = today.arriving
        return @sharing.present(arriving).then { |news| ViewModels::Nothing.new(title: news.title, text: news.text, waits: true) } if arriving

        return NothingPresenter.yet(may_change: today.may_change, coming: today.to_come) if today.unopened

        NothingPresenter.of("All Done for Today", "Nobody comes for another cake today.", coming: today.to_come)
      end
    end
  end
end
