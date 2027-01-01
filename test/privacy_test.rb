# frozen_string_literal: true

# What both apps say of privacy is what PRIVACY.md says, and leads to that file as it was in the version that somebody has.
require "minitest/autorun"
require_relative "../lib/adapters/opening/settings_presenter"

class PrivacyTest < Minitest::Test
  ROOT = File.expand_path("..", __dir__)

  def read(name) = File.read(File.join(ROOT, name), encoding: "UTF-8")
  def privacy = Bakery::ViewModels::Settings.new.tap { |shown| Bakery::Presenters::SettingsPresenter.new(shown) }.privacy
  def version = read("fledge.kdl")[/^version "([^"]+)"/, 1]

  def test_the_settings_say_what_the_policy_says
    assert_equal read("PRIVACY.md").chomp, privacy.text.tr("’", "'")
  end

  def test_the_policy_is_that_of_this_version
    assert_equal "https://github.com/setdef/Cakery/blob/v#{version}/PRIVACY.md", privacy.address
  end

  # Cutter writes the number of a release into the files that its settings list.
  def test_cutter_writes_the_version_wherever_the_address_is
    assert_includes read(".config/cutter.yml"), "path: lib/adapters/opening/settings_presenter.rb"
  end
end
