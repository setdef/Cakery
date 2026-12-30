# frozen_string_literal: true

require_relative "../../bakery/common/output"
require_relative "../../bakery/recipes/output"
require_relative "../words"

module Bakery
  module Presenters
    # Presents why somebody can't do something now, or can't write something down yet.
    class TroublesPresenter
      # Why an order can't go on.
      HINDRANCES = { not_allowed: "You can look at this bakery, and not change it.", canceled: "It was canceled.", handed_over: "It was handed over.", oven_full: "The oven is full." }.freeze

      # Why an order can't go on (AdvanceOrder#hindrance), or nil.
      def hindrance(kind) = kind && HINDRANCES.fetch(kind)

      # An Output::Trouble as a sentence, or nil for none.
      def trouble(trouble)
        return unless trouble

        case trouble.kind
        when :nameless then "It needs a name."
        when :name_taken then "There is a flavor called #{trouble.about} already."
        when :no_ingredient then "Say which ingredient that is."
        when :no_amount then "Say how much #{trouble.about} a tier takes."
        when :unread then "“#{trouble.about}” isn’t a number."
        when :no_room then "Say how much there is room for."
        else "Say what a package is called, and how much it holds."
        end
      end

      # Of an Output::Brought, what will be new in the pantry, or nothing, and what the others bring along.
      def fresh(brought) = brought.fresh.empty? ? "" : "#{Words.list(brought.fresh)} will be new in the pantry."
      def contents(brought)
        from = "#{brought.allergens.empty? ? 'Nothing' : Words.list(brought.allergens)}, from the ingredients."
        brought.unsaid.empty? ? from : "#{from} Nobody has said yet what #{Words.list(brought.unsaid)} contains, which you can do in the pantry."
      end
    end
  end
end
