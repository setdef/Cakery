# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # What there is to see now, for whoever wants a look at it and nothing more.
    module Looked
      # `pair` is a controller and its view model, as House gives them, or nil for what is gone.
      def self.at(pair)
        controller, shown = pair
        controller&.look
        shown
      end
    end
  end
end
