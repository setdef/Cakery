# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # The numbers of AppKit's constants that Step doesn't have, under their names there. They
    # are from Apple's documentation.
    module Numbers
      # NSGridCellPlacement
      NSGridCellPlacementNone = 1
      NSGridCellPlacementTrailing = 3
      # NSGridRowAlignment
      NSGridRowAlignmentNone = 1
      NSGridRowAlignmentFirstBaseline = 2
    end
  end
end
