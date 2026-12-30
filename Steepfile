# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

target :app do
  signature "sig"
  check "lib"
  # step-generate writes no signatures for UIKit, CloudKit, Security, UserNotifications, EventKit, and
  # CoreSpotlight, so what uses them has none to be checked against.
  ignore "lib/main/ios.rb", "lib/screens/ios", "lib/storage/icloud/cloud.rb", "lib/storage/icloud/invitations.rb", "lib/storage/icloud/roster.rb",
    "lib/devices/notifications.rb", "lib/devices/pickup_calendars.rb", "lib/devices/spotlight.rb", "lib/main/macos/icloud.rb"
  library "json", "fileutils", "date", "zlib", "securerandom", "digest", "tmpdir", "openssl"
end
