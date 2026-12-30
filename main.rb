# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

# The bakery: its office on a Mac, and its counter and kitchen on an iPhone and iPad.
require "step"
require_relative "lib/devices/log"
# Before anything of the app's that can fail.
Bakery::Log.watch
require_relative "lib/main/core"

# Of the two systems, only an iPhone's or an iPad's has UIKit. Ruby itself can't tell them
# apart: it says of both that it is for macOS.
ui_kit = begin
  Step.framework("UIKit")
  true
rescue LoadError
  false
end

if ui_kit
  require_relative "lib/main/ios"
  Bakery::IOS.run
else
  # Nearly all that the app makes until somebody can use it stays, and Ruby would go through it again
  # and again meanwhile. The app turns the collections on again as soon as it asks or shows something
  # (MacOS::Opening).
  GC.disable
  require_relative "lib/main/macos"
  Bakery::MacOS.run(pieces: ENV["CAKERY_PIECES"] == "1")
end
