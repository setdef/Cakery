# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # The picture of a cake that stands beside a result of the system's search: the drawing that the
    # app has of it, as a PNG.
    module SearchPicture
      # In points, which the search shows smaller.
      SIDE = 180

      def self.png(cake)
        portrait = CakePortrait.alloc.init_with_frame(Step::CGRect[0, 0, SIDE, SIDE])
        portrait.cake = cake
        bitmap = portrait.bitmap_image_rep_for_caching_display_in_rect(portrait.bounds) or return
        portrait.cache_display_in_rect(portrait.bounds, to_bitmap_image_rep: bitmap)
        none = {} #: Hash[String, untyped]
        bitmap.representation_using_type(Step::NSBitmapImageFileTypePNG, properties: none)
      end
    end
  end
end
