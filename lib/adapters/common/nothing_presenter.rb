# frozen_string_literal: true

require_relative "view_models"

module Bakery
  module Presenters
    # Presents what stands in the place of a list with nothing in it.
    module NothingPresenter
      # The acts that change nothing.
      LOOKING = %i[end_search].freeze

      # `acts` has what somebody can choose there. While the bakery is `coming` from another device, nobody has to add what is about to
      # come, and nobody can tell what it lacks. Somebody who may only look isn't told what to do first.
      def self.of(title, text = "", acts: [], may_change: true, coming: false)
        return ViewModels::Nothing.new(title: "On Its Way from iCloud", text: "This comes with the rest of the bakery.", waits: true) if coming

        looking = acts & LOOKING
        may_change || looking == acts ? ViewModels::Nothing.new(title:, text:, acts:) : ViewModels::Nothing.new(title:, acts: looking)
      end

      # What an empty bakery has to do first.
      def self.yet(may_change:, coming:) = of("No Orders Yet", "Write down the first one, or set your prices and flavors first.", acts: %i[new_order set_up], may_change:, coming:)
    end
  end
end
