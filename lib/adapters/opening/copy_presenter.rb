# frozen_string_literal: true

require_relative "../../bakery/opening/output"
require_relative "../common/reasons_presenter"
require_relative "../common/view_models"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::Copy, one that is being made or brought back.
    class CopyPresenter
      # What each kind of work is called, and the title for when there is nothing to show for it.
      TITLES = {
        copying: ["Copying the Bakery", "There is no copy."], locking: ["Locking the Copy", "There is no copy."],
        fetching: ["Getting the Copy from iCloud", "The copy wasn’t brought back."], bringing_back: ["Bringing Back the Copy", "The copy wasn’t brought back."]
      }.freeze
      UNCHANGED = " Nothing has changed."

      def initialize(shown) = @shown = shown

      # An Output::Copy.
      def copy(copy)
        title, failed = TITLES.fetch(copy.kind)
        @shown.title = title
        @shown.more = copy.more
        @shown.done = copy.done
        @shown.words = words(copy)
        @shown.trouble = copy.trouble && ViewModels::Notice.new(failed, "#{ReasonsPresenter.new.words(copy.trouble)}#{after(copy)}", :copies)
        @shown.wrong_password = copy.wrong_password
      end

      private

      # What has yet to come from iCloud is before the rest, and then comes the password.
      def words(copy)
        return copy.files&.then { |here, all| "#{here} of #{all} files are here" } || "Waiting for iCloud…" if copy.fetching

        copy.done.zero? && copy.locked ? "Working on the password…" : "#{(copy.done * 100).floor}% done"
      end

      # Whoever tries another password needn't hear that nothing has changed.
      def after(copy) = (UNCHANGED if %i[fetching bringing_back].include?(copy.kind) && !copy.wrong_password)
    end
  end
end
