# frozen_string_literal: true

module Bakery
  # Staff no longer show a cake.
  class StopShowing
    # `showpieces` is the repository of these, and `acts` has each act count as one.
    def initialize(showpieces:, acts:)
      @showpieces = showpieces
      @acts = acts
    end

    def drop(id) = @acts.act("Remove Showpiece") { @showpieces.remove(id) }
  end
end
