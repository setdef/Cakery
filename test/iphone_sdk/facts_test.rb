# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "minitest/autorun"
require "step"
require_relative "../support/watch"
require "step/ios/facts_file"
require "tmpdir"

# The facts of the bakery's screens for an iPhone, as an iPhone's compiler takes
# them. It needs the iPhone SDK, so no task of the Rakefile runs it.
class FactsTest < Minitest::Test
  FOLDER = File.expand_path("../../lib", __dir__)
  FILES = Dir[File.join(FOLDER, "{screens/ios,screens/apple,devices,storage/icloud}", "**", "*.rb")] + [File.join(FOLDER, "main/ios.rb")]

  def test_a_compiler_takes_the_facts_of_the_app
    Dir.mktmpdir do |folder|
      path = File.join(folder, "facts.m")
      File.write(path, Step::FactsFile.new(Step::AppSource.new(FILES)).text)
      out, status = Watch.capture("xcrun", "--sdk", "iphoneos", "clang", "-fsyntax-only", "-arch", "arm64", "-fobjc-arc", "-Wno-deprecated-declarations", path)

      assert status&.success?, out
    end
  end
end
