# frozen_string_literal: true

require_relative "../../bakery/help/output"
require_relative "../common/view_models"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::Help, the help and what somebody asked for of it.
    class HelpPresenter
      def initialize(shown)
        @shown = shown
        shown.title = "Cakery Help"
      end

      def help(there:, folder:)
        @shown.there = there
        @shown.folder = folder
      end

      # An Output::HelpPage, or that there is none.
      def page(page)
        @shown.page = shown(page)
      end

      def gone
        @shown.page = nil
      end

      # Each page that has some words, and these.
      def found(pages, words)
        @shown.pages = pages.map { |page| shown(page) }
        @shown.nothing = (ViewModels::Nothing.new(title: "Nothing About “#{words.strip}”", text: "Try another word for it, or fewer words.") if pages.empty?)
      end

      private

      def shown(page) = ViewModels::HelpPage.new(page.path, page.title, page.summary)
    end
  end
end
