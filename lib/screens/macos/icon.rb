# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # The app's icon, which it draws itself, since a program with no app around it has Ruby's.
    module Icon
      SIDE = 512
      # Apple's icons leave this much of the square empty around their shape.
      MARGIN = 50

      class << self
        # Presents the color of the plate, and the cake on it.
        attr_accessor :presenter
      end

      def self.image
        Step::NSImage.image_with_size(Step::CGSize[SIDE, SIDE], flipped: true) do |_rect|
          plate = Step::CGRect[MARGIN, MARGIN, SIDE - (2 * MARGIN), SIDE - (2 * MARGIN)]
          Build.color(presenter.sky).set_fill
          Step::NSBezierPath.bezier_path_with_rounded_rect(plate, x_radius: 92, y_radius: 92).fill
          context = Step::NSGraphicsContext.current_context&.cg_context or next false
          Step.cg_context_translate_ctm(context, 90, 80)
          Painter.paint(context, presenter.cake(SIDE - 180))
          true
        end
      end
    end
  end
end
