# frozen_string_literal: true

require_relative "../../bakery/opening/output"
require_relative "../common/nothing_presenter"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::AtWork.
    class AtWorkPresenter
      # `people` has the words for several people in one bakery, as ICloudPeoplePresenter does.
      def initialize(shown, people)
        @shown = shown
        @people = people
      end

      # An Output::AtWork.
      def at_work(now)
        @shown.name = now.name
        @shown.may_change = now.may_change
        @shown.why_not = now.may_change ? nil : @people.only_to_look
        @shown.changed_order = now.changed_order
      end

      def ready_for_draft
        @shown.missing = nil
      end

      def lacks_flavors(may_change:, coming:)
        title = "A Cake Needs a Flavor"
        @shown.missing =
          if coming then ViewModels::Nothing.new(title:, text: "The flavors are on their way from iCloud, with the rest of the bakery. Try again once they are here.", waits: true)
          else NothingPresenter.of(title, "Add the first flavor, with what a tier of it takes, or put back what every bakery begins with.", acts: %i[new_flavor put_back], may_change:)
          end
      end
    end
  end
end
