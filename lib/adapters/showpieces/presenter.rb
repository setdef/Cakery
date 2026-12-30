# frozen_string_literal: true

require_relative "../../bakery/showpieces/output"
require_relative "../cakes/looks_presenter"
require_relative "../common/about_presenter"
require_relative "../common/nothing_presenter"
require_relative "../common/view_models"
require_relative "../words"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::ShowpiecesList, the cakes that the bakery shows to whoever has yet to decide.
    class ShowpiecesPresenter
      def initialize(shown) = @shown = shown

      # An Output::Showpieces.
      def showpieces(showpieces)
        @shown.cakes = showpieces.all.map { |one| ViewModels::Showpiece.new(one.id, one.name, LooksPresenter.new.look(one.look), "#{one.name}, #{Words.tiers(one.cake.tiers)}", Words.size(one.cake)) }
        @shown.card = showpieces.selected&.then { |idea| about(idea) }
        @shown.nothing = (nothing(showpieces) if showpieces.all.empty?)
      end

      private

      def about(idea)
        cake = idea.cake
        facts = { "Cake" => Words.size(cake), "Flavors" => Words.list(cake.flavors), "Message" => cake.message, "Contains" => Words.contents(cake.contains, cake.unsaid) }
        AboutPresenter.new.about(idea.name, "#{Words.money(idea.price)} at today’s prices", facts, {})
      end

      def nothing(showpieces)
        NothingPresenter.of("No Showpieces Yet", "Show customers cakes that you are proud of. Whoever likes one can have one like it.", acts: %i[new_showpiece], may_change: showpieces.may_change, coming: showpieces.coming)
      end
    end
  end
end
