# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "rbconfig"
require_relative "watch"

# Runs a script in a Ruby of its own, so that a crash or a deadlock is a failure and not the end
# of the run. That Ruby has the gems of the one that starts it.
module Child
  BACKTRACES = File.expand_path("backtraces.rb", __dir__)

  # What the script printed on either stream, and its status, or nil when it hung and was ended.
  def child(script, env: {}, ruby: RbConfig.ruby)
    Watch.capture(env, ruby, "-W0", "-r", BACKTRACES, "-e", "require \"step\"\n#{script}")
  end
end
