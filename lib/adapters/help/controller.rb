# frozen_string_literal: true

module Bakery
  module Controllers
    # The help.
    class Help
      # `see` answers _SeesHelp.
      def initialize(see) = @see = see

      def look = @see.look
      # Each asks for a page: the one about one of SeeHelp::ABOUT, or with nil, the contents, the one at a path that somebody has from
      # elsewhere, or the contents, and the one at a path, or none.
      def look_at(topic = nil) = @see.look_at(topic)
      def open(path) = @see.open(path)
      def find(path) = @see.look_for(path)
      # The pages that somebody looks for by these words, the likeliest first.
      def look_up(words) = @see.look_up(words)
    end
  end
end
