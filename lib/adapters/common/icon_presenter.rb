# frozen_string_literal: true

require_relative "../cakes/cake_presenter"
require_relative "../cakes/view_models"

module Bakery
  module Presenters
    # Presents the app's icon: a cake on a plate of sky.
    class IconPresenter
      # The cake on it, as CakePresenter takes one.
      class Emblem < Data.define(:tier_inches, :piping, :icing)
        def tiers = tier_inches.size
        def round? = true
      end

      def sky = ViewModels::Paint.new(0.69, 0.84, 0.95)
      # The cake as a Picture, in a square of so many points.
      def cake(side) = CakePresenter.new(Emblem.new([6, 9, 12], 3, ViewModels::Paint.new(0.98, 0.76, 0.82))).fitting(side, side).picture
    end
  end
end
