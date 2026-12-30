# frozen_string_literal: true

require_relative "../../bakery/cakes/output"
require_relative "../words"
require_relative "looks_presenter"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::CakeForm, what somebody fills in of a cake.
    class CakeFormPresenter
      # The fonts that a bakery writes on cakes most.
      FONTS = ["Snell Roundhand", "Marker Felt", "American Typewriter", "Helvetica Neue"].freeze
      LOOKS = LooksPresenter.new

      def initialize(shown) = @shown = shown

      # An Output::CakeForm.
      def cake(form)
        look = LOOKS.look(form.look)
        @shown.editable = form.editable
        @shown.look = look
        @shown.tiers = look.tiers
        @shown.most_tiers = form.most_tiers
        @shown.sizes = form.sizes
        @shown.shape = form.look.shape
        @shown.shapes = form.shapes
        @shown.icing = look.icing
        @shown.message = form.message
        @shown.font = look.font
        @shown.fonts = FONTS | [look.font]
        prices(form)
      end

      # An Output::Look, some of an Output::Piece, and whether a text says the sizes of the tiers.
      def saying(look)
        @shown.saying = LOOKS.look(look)
      end

      def letters(pieces)
        @shown.letters = LOOKS.pieces(pieces)
      end

      def sizes(fit)
        @shown.sizes_fit = fit
      end

      private

      def prices(form)
        price = Words.money(form.price)
        piping = Words.piping(form.piping, form.most_piping)
        @shown.tiers_and_price = "#{Words.tiers(form.look.tiers)}, #{price}"
        @shown.piping = form.piping
        @shown.most_piping = form.most_piping
        @shown.piping_in_words = piping
        @shown.piping_and_price = "#{piping}, #{price}"
      end
    end
  end
end
