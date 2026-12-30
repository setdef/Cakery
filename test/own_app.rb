# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "etc"
require "fileutils"
require "rbconfig"
require "tmpdir"
require_relative "support/child"

# The office as an app of its own, which has an identifier. From a clone, the program is Ruby.
class OwnApp
  include Child

  LOAD = "require #{File.expand_path('../lib/main/core', __dir__).dump}\nrequire #{File.expand_path('../lib/main/macos', __dir__).dump}\n"

  attr_reader :identifier

  # A trial has a name of its own, so the settings of whoever runs this stay as they are.
  def initialize(trial)
    @trial = trial
    @identifier = "com.setdef.step.example.bakery.desktop.#{trial}"
  end

  # macOS goes by the account, and not by HOME.
  def settings(identifier = self.identifier) = File.join(Etc.getpwuid.dir, "Library", "Preferences", "#{identifier}.plist")

  # What a script printed that ran as the app, or from a clone.
  def said(script, **env)
    Dir.mktmpdir do |folder|
      contents = File.join(folder, "Cakery.app", "Contents")
      program = File.join(contents, "MacOS", "Cakery")
      FileUtils.mkdir_p(File.dirname(program))
      File.write(File.join(contents, "Info.plist"), plist("CFBundleIdentifier" => identifier, "CFBundleName" => "Cakery", "CFBundleExecutable" => "Cakery"))
      File.symlink(RbConfig.ruby, program)
      said_by_ruby(script, ruby: program, **env)
    end
  end

  def said_by_ruby(script, ruby: RbConfig.ruby, **env) = child(LOAD + script, ruby:, env: { "CAKERY_TRIAL" => @trial, **env.transform_keys(&:to_s) }).first

  def plist(texts) = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<plist version=\"1.0\"><dict>#{texts.map { |key, text| "<key>#{key}</key><string>#{text}</string>" }.join}</dict></plist>\n"
end
