# frozen_string_literal: true

require_relative "../cakes/view_models"

module Bakery
  module ViewModels
    # A cake to show, with its name, the same with how many tiers it has, and what size it is.
    class Showpiece < Data.define(:id, :name, :look, :words, :size)
    end

    # A form for a cake to show: what a CakeForm has, whether it is `new`, its title, what the button says that writes it down, its name, whether
    # somebody would lose something with it, what to ask them then, what stands on the button that leaves it, why it can't be written down yet,
    # or nil, whether it can, and its id once it is written down.
    class ShowpieceForm < Struct.new(*CakeForm.members, :new, :title, :done, :name, :changed, :question, :discard, :trouble, :complete, :written)
    end

    # The cakes that the bakery shows: a Showpiece for each, the About of the selected one, or nil, and what to say in the place of none, or
    # nil.
    class ShowpiecesList < Struct.new(:cakes, :card, :nothing)
    end
  end
end
