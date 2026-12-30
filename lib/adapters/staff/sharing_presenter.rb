# frozen_string_literal: true

require_relative "../../bakery/staff/output"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::Sharing, how the bakery is shared.
    class SharingPresenter
      # `words` has those for what the app shares through, such as an ICloudSharingPresenter.
      def initialize(shown, words)
        @shown = shown
        @words = words
      end

      # An Output::Sharing.
      def sharing(now)
        headline = now.headline
        @shown.news = now.news&.then { |news| @words.present(news) }
        @shown.headline = headline ? @words.present(headline).title : (@words.only_to_look if now.only_to_look)
        @shown.busy = now.busy
        @shown.longest_look = now.longest_look
      end

      # An Output::News of why nothing new came, or nil once it is here.
      def looked(why, up_to_date:)
        news = why && @words.present(why)
        @shown.outcome = news
        @shown.spoken = up_to_date || news.nil? ? "Up to Date" : news.title
      end

      # How somebody has to choose to begin, or nil.
      def beginning(choice)
        @shown.beginning = choice && @words.beginning(choice)
      end
    end
  end
end
