# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

# Draws the icon's files again, as the app draws its own: bundle exec ruby packaging/icon/draw.rb
require "step"
require "fileutils"
require "tmpdir"
require_relative "../../lib/main/core"
require_relative "../../lib/main/macos"

Icon = Bakery::MacOS::Icon

# An iPhone rounds the corners itself, and takes no empty border.
def draw(path, side, whole: false)
  map = Step::NSBitmapImageRep.alloc.init_with_bitmap_data_planes(
    nil, pixels_wide: side, pixels_high: side, bits_per_sample: 8, samples_per_pixel: 4, has_alpha: true, is_planar: false,
    color_space_name: Step::NSDeviceRGBColorSpace, bytes_per_row: 0, bits_per_pixel: 0
  )
  Step::NSGraphicsContext.save_graphics_state
  Step::NSGraphicsContext.current_context = Step::NSGraphicsContext.graphics_context_with_bitmap_image_rep(map)
  border = whole ? side * Icon::MARGIN / Icon::SIDE.to_f : 0
  if whole
    Bakery::MacOS::Build.color(Icon.presenter.sky).set_fill
    Step.ns_rect_fill(Step::CGRect[0, 0, side, side])
  end
  Icon.image.draw_in_rect(Step::CGRect[-border, -border, side + (2 * border), side + (2 * border)])
  Step::NSGraphicsContext.restore_graphics_state
  File.binwrite(path, map.representation_using_type(Step::NSBitmapImageFileTypePNG, properties: {}).then { |data| data.is_a?(String) ? data : data.bytes.read_bytes(data.length) })
end

draw(File.join(__dir__, "cakery-1024.png"), 1024, whole: true)
Dir.mktmpdir do |folder|
  set = File.join(folder, "cakery.iconset")
  FileUtils.mkdir_p(set)
  [16, 32, 128, 256, 512].each do |side|
    draw(File.join(set, "icon_#{side}x#{side}.png"), side)
    draw(File.join(set, "icon_#{side}x#{side}@2x.png"), side * 2)
  end
  system("iconutil", "-c", "icns", "-o", File.join(__dir__, "cakery.icns"), set, exception: true)
end
