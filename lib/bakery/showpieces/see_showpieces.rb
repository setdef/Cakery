# frozen_string_literal: true

require_relative "output"
require_relative "../common/telling"
require_relative "../order"

module Bakery
  # Somebody looks at the cakes that the bakery shows.
  class SeeShowpieces
    # `showpieces` is the repository of these, `prices` has the price list, `clock` the time, and `permission` whether whoever has this
    # device may change the bakery. `coming` says whether more of the bakery is on its way from another device, and `output` answers
    # _ShowpiecesOutput.
    def initialize(showpieces:, prices:, clock:, permission:, coming:, output:)
      @showpieces = showpieces
      @prices = prices
      @clock = clock
      @permission = permission
      @coming = coming
      @output = output
    end

    # `selected` is the id of one, of which there is more to see, or nil.
    def look(selected = nil)
      all = @showpieces.all.map { |one| Output::IdeaInList.new(one.id, one.name, Telling.cake(one.cake), Telling.look(one.cake)) }
      one = selected && @showpieces.find(selected)
      @output.showpieces(Output::Showpieces.new(all:, selected: one && told(one), may_change: @permission.may_change?, coming: @coming.call))
    end

    private

    def told(one) = Output::Idea.new(name: one.name, cake: Telling.cake(one.cake), price: Order.quote(one.cake, @prices.prices, @clock.now).price)
  end
end
