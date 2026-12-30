# frozen_string_literal: true

module Bakery
  module Output
    # A page of the help, by its path there.
    class HelpPage < Data.define(:path, :title, :summary)
    end
  end
end
