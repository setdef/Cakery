# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  # What stands on the buttons, the fields, and the titles of the screens, whatever the bakery has. A presenter gives it, so no screen
  # types a word of its own.
  module Named
    class << self
      # The texts by their names, by the part of the work that they are in.
      attr_writer :names

      # One of them. `values` go into the places that it has for some.
      def [](part, name, *values)
        text = @names.fetch(part).fetch(name)
        values.empty? ? text : format(text, *values)
      end
    end
  end
end
