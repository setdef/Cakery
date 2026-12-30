# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

source "https://rubygems.org"

# No gem server has Step: the gem named step on RubyGems.org is another project's. bin/setup
# downloads the gems of its release into vendor/cache, where Bundler and Fledge look first. On a
# Mac they take the one that is compiled already.
gem "step", "0.1.0"
# Judges whether the password of a copy is too easy to guess.
gem "zxcvbn", "~> 1.0"

group :development do
  # Makes the apps for a Mac, and for an iPhone and iPad.
  gem "fledge", "~> 0.37.0"
  gem "minitest", "~> 5.27"
  # Reads the app's Ruby files, for step-facts and for a test.
  gem "prism", "~> 2.2"
  gem "rake"
  # Later ones have signatures of Gem::Package, which sig/bakery.rbs declares.
  gem "rbs", "~> 4.2.0"
  gem "steep", "~> 2.1"
end
