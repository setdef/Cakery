# frozen_string_literal: true

require_relative "output"
require_relative "work_today"
require_relative "../common/telling"

module Bakery
  # Whoever is at the counter or in the kitchen looks at what comes next today.
  class SeeToday
    # `work` is a WorkToday, `sharing` a ShareBakery, and `output` answers `today` with an Output::Today.
    def initialize(work, sharing:, output:)
      @work = work
      @sharing = sharing
      @output = output
    end

    def look
      stages = @work.steps.map { |stage, orders| [stage.name, orders.map { |order| Telling.order(order) }] } #: Array[[String, Array[Output::Order]]]
      @output.today(Output::Today.new(now: @work.now, headline: @sharing.headline, stages:, unopened: @work.unopened?, may_change: @work.may_change?, to_come: @sharing.to_come?, arriving: (@sharing.news if @sharing.arriving?)))
    end
  end
end
