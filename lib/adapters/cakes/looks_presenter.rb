# frozen_string_literal: true

require_relative "../../bakery/cakes/output"
require_relative "../words"
require_relative "view_models"

module Bakery
  module Presenters
    # Presents a cake for whatever draws it.
    class LooksPresenter
      # An Output::Look.
      def look(look)
        ViewModels::Cake.new(tiers: look.tiers, tier_inches: look.tier_inches, round: look.round, icing: color(look.icing), piping: look.piping, message: look.message, font: look.font,
                             pieces: pieces(look.pieces), words: Words.cake(look))
      end

      # Some of an Output::Piece.
      def pieces(pieces) = pieces.map { |piece| ViewModels::Piece.new(piece.words, piece.tint&.then { |tint| color(tint) }, piece.size, piece.bold, piece.italic, piece.underline) }
      # An Output::Tint.
      def color(tint) = ViewModels::Color.new(tint.red, tint.green, tint.blue, tint.dark)
    end
  end
end
