# frozen_string_literal: true

require_relative "../common/view_models"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::NewPassword, the one that somebody makes up for a copy.
    class PasswordPresenter
      def initialize(shown)
        @shown = shown
        shown.question = ViewModels::Notice.new("Lock the Copy with a Password", "Nobody can open the copy without this password, and nobody can find it out for you. The app doesn’t keep it. Write it down, or keep it in a password manager.", :copies)
      end

      # Whether there is one to lock with, whether what somebody typed differs already, and whether it is easy to guess.
      def password(complete:, differs:, easy:)
        @shown.complete = complete
        @shown.why_not = ("The two passwords aren’t the same." if differs)
        @shown.warning = ("This password is easy to guess. Three or four words that have nothing to do with each other are harder." if easy)
      end
    end
  end
end
