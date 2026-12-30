# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "cake_fields"

module Bakery
  module IOS
    # The fields of a sheet for a cake to show, with the name that it has there.
    class ShowpieceFields < CakeFields
      private

      def sections = { Named[:cakes, :showpiece] => [name], **cake }
      def name = text(Named[:cakes, :name_such_as_garden_party], C::UIKeyboardTypeDefault, ->(draft) { draft.name }) { |name| @controller.name(name) }
    end
  end
end
