# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "bundler"
require "rbconfig"

# These read the source and the help, with gems that the others can't have beside theirs.
READING = %w[boundaries help].map { |name| "test/#{name}_test.rb" }.freeze
# What a file of tests loads when it needs Step, and so a Mac. A test of a part for the iPhone has a
# stand-in for UIKit, which no Mac has.
OF_STEP = %r{^\s*require(?:_relative)? "(?:step\b|nothing_unheard|own_app|support/(?:child|windows)|\.\./lib/(?:devices/|screens/(?:apple|macos)/|storage/icloud/|main/macos"))}
WITH_STEP, CORE = (Dir["test/*_test.rb"].sort - READING).partition { |file| File.read(file, encoding: "UTF-8").match?(OF_STEP) }
SIGNATURES = "sig/frameworks"

# Each file has a Ruby of its own, since some change what the app has for all that follows.
def run_each(files, env = {}, *prefix)
  failed = files.reject { |file| system(env, *prefix, RbConfig.ruby, file) }
  abort "Failed: #{failed.join(', ')}" if failed.any?
end

# Gives the block the environment for the gems of a Gemfile in gemfiles/.
def with_gems_of(name)
  Bundler.with_unbundled_env { yield({ "BUNDLE_GEMFILE" => File.expand_path("gemfiles/#{name}.gemfile", __dir__) }) }
end

desc "Run the tests that need no Step, on any system"
task(:core) { with_gems_of("core") { |gems| run_each(CORE, gems, "bundle", "exec") } }

desc "Test the boundaries between the parts, and the help"
task(:reading) { with_gems_of("reading") { |gems| run_each(READING, gems, "bundle", "exec") } }

desc "Run the tests that need Step. CAKERY_WINDOWS=1 also runs those that open windows."
task(:step) { run_each(WITH_STEP) }

desc "Make the help that the app shows of the Markdown in docs/"
task(:help) { with_gems_of("reading") { |gems| sh(gems, "bundle", "exec", RbConfig.ruby, "help/make.rb") } }

desc "Check the types"
task :types do
  sh "bundle", "exec", "step-generate", SIGNATURES
  # Steep reads no signatures outside the project's folder.
  rm_rf "sig/step"
  cp_r File.join(Gem::Specification.find_by_name("step").gem_dir, "sig"), "sig/step"
  sh "bundle", "exec", "steep", "check"
end

# Runs Fledge's program with none of Bundler's settings, which are for this project's Gemfile.
def fledge(*words)
  program = File.join(Gem::Specification.find_by_name("fledge").gem_dir, "libexec", "fledge")
  Bundler.with_unbundled_env { sh(program, *words) }
end

# The project as Git has it, with Step's source in place of its Mac build, which an iPhone can't
# use. An app holds the .gem file of each of its gems, too, and Apple notarizes none in which a
# compiled file isn't signed, as in the Mac build of Step's.
def copy_with_step_as_source(copy)
  rm_rf copy
  files = IO.popen(%w[git ls-files -z], &:read).split("\0").select { |file| File.file?(file) } + Dir["vendor/cache/step-*.gem"]
  files.each do |file|
    mkdir_p File.dirname(File.join(copy, file)), verbose: false
    cp file, File.join(copy, file), verbose: false
  end
  gemfile = File.join(copy, "Gemfile")
  line = /^gem "step", "[^"]+"$/
  abort "Gemfile has no line for Step" unless File.read(gemfile).match?(line)
  File.write(gemfile, File.read(gemfile).sub(line) { |found| "#{found}, force_ruby_platform: true" })
  copy
end

# Puts more keys at the end of a property list.
def add_keys(list, keys)
  text = File.read(list)
  ending = "</dict>\n</plist>\n"
  abort "#{list} doesn't end as a property list does" unless text.end_with?(ending)
  File.write(list, "#{text.delete_suffix(ending)}#{keys}#{ending}")
end

# The entitlements for CloudKit, and for the notifications with which it tells of changes. Fledge
# and Xcode go by the profile for whether these are for development.
def cloud_entitlements(container, notifications)
  <<~XML.gsub(/^/, "\t")
    <key>com.apple.developer.icloud-services</key>
    <array><string>CloudKit</string></array>
    <key>com.apple.developer.icloud-container-identifiers</key>
    <array><string>#{container}</string></array>
    <key>#{notifications}</key>
    <string>development</string>
  XML
end

SHARES = "\t<key>CKSharingSupported</key>\n\t<true/>\n"

# The iCloud container that a provisioning profile is for.
def container_of(profile)
  text = IO.popen(["security", "cms", "-D", "-i", profile], &:read)
  container = IO.popen(["plutil", "-extract", 'Entitlements.com\.apple\.developer\.icloud-container-identifiers.0', "raw", "-"], "r+") do |plutil|
    plutil.write(text)
    plutil.close_write
    plutil.read.chomp
  end
  $?.success? ? container : abort("#{profile} is for no iCloud container")
end

def warn_of_no_sharing(missing) = warn("This app can't share a bakery through iCloud, since you gave no #{missing}.")

desc "Make the Mac app in dist/. Give an identity and a provisioning profile to sign it, so that it shares through iCloud, and a notary profile to notarize it."
task :mac, %i[identity profile notary] do |_task, given|
  copy = copy_with_step_as_source("tmp/mac")
  options = given.identity ? ["--sign", given.identity] : []
  if given.profile
    profile = File.expand_path(given.profile)
    # A Developer ID profile allows Production alone, and Fledge then takes that.
    environment = "\t<key>com.apple.developer.icloud-container-environment</key>\n\t<string>Development</string>\n"
    add_keys("#{copy}/packaging/mac.entitlements", cloud_entitlements(container_of(profile), "com.apple.developer.aps-environment") + environment)
    add_keys("#{copy}/packaging/mac.plist", SHARES)
    options.push("--provisioning-profile", profile)
  else
    warn_of_no_sharing("provisioning profile")
  end
  options.push("--notarize", given.notary) if given.notary
  fledge("build", *options, "--out", File.expand_path("dist"), copy)
end

# Has Xcode do something with the project of the iPhone's app that is in a folder, for a team.
def xcode(action, folder, team, *more)
  sh "xcodebuild", "-project", "#{folder}/Cakery-ios/Cakery.xcodeproj", "-scheme", "Cakery", "-configuration", "Release",
     "-destination", "generic/platform=iOS", "-derivedDataPath", "tmp/xcode", "-allowProvisioningUpdates",
     "DEVELOPMENT_TEAM=#{team}", "CODE_SIGN_STYLE=Automatic", *more, action
end

# Builds and signs it for the devices of a team, and gives the path of the app.
def sign_for_devices(folder, team)
  xcode("build", folder, team, "CODE_SIGN_IDENTITY=Apple Development")
  File.expand_path("tmp/xcode/Build/Products/Release-iphoneos/Cakery.app")
end

# Makes what App Store Connect takes, or hands it over at once. Each build of a version needs a number that is higher than that of
# the one before, so it is the time, in UTC.
def give_to_the_store(folder, team, upload:)
  rm_rf ["tmp/Cakery.xcarchive", "#{folder}/store"]
  xcode("archive", folder, team, "-archivePath", "tmp/Cakery.xcarchive", "CURRENT_PROJECT_VERSION=#{Time.now.utc.strftime('%Y%m%d%H%M')}")
  File.write("tmp/store.plist", <<~XML)
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
    <plist version="1.0">
    <dict>
    	<key>method</key>
    	<string>app-store-connect</string>
    	<key>destination</key>
    	<string>#{upload ? 'upload' : 'export'}</string>
    	<key>iCloudContainerEnvironment</key>
    	<string>Production</string>
    	<key>manageAppVersionAndBuildNumber</key>
    	<false/>
    </dict>
    </plist>
  XML
  sh "xcodebuild", "-exportArchive", "-archivePath", "tmp/Cakery.xcarchive", "-exportPath", "#{folder}/store", "-exportOptionsPlist", "tmp/store.plist", "-allowProvisioningUpdates"
end

# Has the host of the app for iPhone and iPad share through a container.
def share_through(container, host)
  add_keys("#{host}/Host/Info.plist", <<~XML.gsub(/^/, "\t") + SHARES)
    <key>BakeryContainer</key>
    <string>#{container}</string>
    <key>UIBackgroundModes</key>
    <array><string>remote-notification</string></array>
  XML
  File.write("#{host}/Cakery.entitlements", <<~XML)
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
    <plist version="1.0">
    <dict>
    #{cloud_entitlements(container, 'aps-environment').chomp}
    </dict>
    </plist>
  XML
  File.write("#{host}/project.yml", "#{File.read("#{host}/project.yml").chomp}\n        CODE_SIGN_ENTITLEMENTS: Cakery.entitlements\n")
end

# Writes the Xcode project of the app for iPhone and iPad into a folder. The block gets the copy of the project that it is made of,
# and gives the other files that the app has to know Apple's names of.
def write_iphone_project(folder, container: nil, copy: "tmp/iphone")
  copy_with_step_as_source(copy)
  more = block_given? ? yield(copy) : []
  core = %w[core sample trial ios].map { |name| "lib/main/#{name}.rb" }
  parts = %w[bakery adapters storage devices screens/apple screens/ios].map { |name| "lib/#{name}" }
  # What the app has to know of Apple's frameworks.
  sh "bundle", "exec", "step-facts", "#{copy}/packaging/iphone/Host/step_facts.m", "main.rb", *core, *parts, *more
  container ? share_through(container, "#{copy}/packaging/iphone") : warn_of_no_sharing("container")
  fledge("ios", "project", "--out", File.expand_path(folder), copy)
end

desc "Write the Xcode project of the app for iPhone and iPad in dist/. Give a team to build and sign the app too, and an iCloud container of that team's, so that it shares."
task :iphone, %i[team container] do |_task, given|
  write_iphone_project("dist", container: given.container)
  puts sign_for_devices("dist", given.team) if given.team
end

desc "Make the app for TestFlight and the App Store in dist/store/, for a team and its iCloud container. With `upload`, hand it to App Store Connect, which has to have an entry for it."
task :store, %i[team container upload] do |_task, given|
  abort "Give a team and an iCloud container, as in rake 'store[TEAM,CONTAINER]'." unless given.team && given.container
  write_iphone_project("dist", container: given.container)
  give_to_the_store("dist", given.team, upload: given.upload == "upload")
end

# The files of test/ that one of them requires, and those that these require, itself included.
def tests_with(file, found = [])
  return found if found.include?(file) || !file.start_with?("test/")

  found << file
  File.read(file, encoding: "UTF-8").scan(/^\s*require_relative "([^"]+)"/).flatten.each { |name| tests_with("#{File.join(File.dirname(file), name).then { |path| Pathname(path).cleanpath }}.rb", found) }
  found
end

# Has the app in a copy of the project begin with test/phone.rb, which then begins the app itself.
def begin_with_tests(copy)
  mv "#{copy}/main.rb", "#{copy}/app.rb"
  File.write("#{copy}/main.rb", "require_relative \"test/support/said_at_once\"\nrequire_relative \"test/phone\"\n")
  change = lambda do |file, from, to|
    text = File.read("#{copy}/#{file}", encoding: "UTF-8")
    abort "#{file} has no #{from}" unless text.include?(from)
    File.write("#{copy}/#{file}", text.sub(from) { to })
  end
  change.call("test/phone.rb", 'require_relative "../main"', 'require_relative "../app"')
  # An app has no gem of a group for development.
  minitest = File.read("#{copy}/Gemfile", encoding: "UTF-8")[/^ +gem "minitest".*\n/] or abort "Gemfile has no line for Minitest"
  change.call("Gemfile", minitest, "")
  change.call("Gemfile", "group :development do", "#{minitest.strip}\ngroup :development do")
  change.call("packaging/iphone/project.yml", "com.setdef.step.example.bakery.mobile", OnDevices::IDENTIFIER)
end

desc "Run test/phone.rb on each iPhone and iPad that is connected and unlocked, for a team. `only` is a pattern for the names of some tests."
task :phone, %i[team only] do |_task, given|
  require_relative "test/support/on_devices"
  abort "Give a team, as in rake 'phone[TEAM]'." unless given.team
  devices = OnDevices.connected
  abort "No iPhone or iPad is connected." if devices.empty?
  write_iphone_project("tmp/tests", copy: "tmp/iphone-tests") do |copy|
    begin_with_tests(copy)
    tests_with("test/phone.rb") + ["test/support/said_at_once.rb"]
  end
  OnDevices.new(sign_for_devices("tmp/tests", given.team), only: given.only).run(devices) or abort "Not every test passed on every device."
end

task default: %i[core reading step types]
