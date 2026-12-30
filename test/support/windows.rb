# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

# Leaves out a file of tests that shows windows, which would open over whatever somebody at
# this Mac is doing. Require it before anything that has AppKit.
if ENV.fetch("CAKERY_WINDOWS", ENV.fetch("CI", "")).empty?
  puts "#{File.basename($PROGRAM_NAME)} opens windows, so it is left out. CAKERY_WINDOWS=1 runs it."
  exit
end
