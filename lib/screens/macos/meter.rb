# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # How full something is, only to look at. A click, a drag, or a drop goes to what the
    # meter is on. An NSLevelIndicator takes a click even when nobody can edit it.
    class Meter < Step::NSLevelIndicator
      def hit_test(_point) = nil
      def accepts_first_responder = false
    end
  end
end
