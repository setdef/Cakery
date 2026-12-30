# frozen_string_literal: true

require_relative "../adapters/common/controller"
require_relative "../adapters/common/names_presenter"
require_relative "../adapters/common/view_models"
require_relative "../bakery/common/choose_names"

module Bakery
  # Puts together what a screen has of some names that somebody chooses.
  module NamesAtHand
    # `list` is a NameList, `chosen` gives the names that are chosen now, and the block takes others.
    def self.of(list, chosen, &) = ViewModels::Names.new.then { |shown| [Controllers::Names.new(ChooseNames.new(list, chosen, Presenters::NamesPresenter.new(shown), &)), shown] }
  end
end
