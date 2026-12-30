# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "tmpdir"

module Bakery
  module MacOS
    # Hands the event of a pickup to the Mac's calendar app, whichever that is, which asks where to
    # put it. A Mac has no screen of the system's for that, and this takes no leave.
    class PickupFile
      # `open` opens a file with the app that the Mac has for it, and says whether there is one.
      # `folder` is where the file goes, for that app to read in its own time.
      def initialize(open: ->(path) { Step::NSWorkspace.shared_workspace.open_url(Step::NSURL.file_url_with_path(path)) }, folder: Dir.tmpdir)
        @open = open
        @folder = folder
      end

      # Hands over a CalendarEntry. Returns whether an app took it.
      def hand_over(entry)
        path = File.join(@folder, "Bakery Pickup #{entry.order}.ics")
        File.write(path, entry.file)
        @open.call(path)
      end
    end
  end
end
