# frozen_string_literal: true

module Bakery
  module ViewModels
    # A page of the help, by its path there.
    class HelpPage < Data.define(:path, :title, :summary)
      # What a list knows it by.
      def id = path
    end

    # The help. While nobody has written any, it isn't `there`, and no screen offers it. It has a title, and the folder where the pages are.
    # `page` is the HelpPage that somebody asked for, or nil, `pages` those that have the words that they look for, and `nothing` what stands in
    # the place of these where there is none.
    class Help < Struct.new(:there, :title, :folder, :page, :pages, :nothing)
    end
  end
end
