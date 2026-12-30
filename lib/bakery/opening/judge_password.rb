# frozen_string_literal: true

module Bakery
  # Says whether a password is too easy to guess, for somebody who has the locked copy and a fast
  # computer. The gem `zxcvbn` works out how many guesses a password takes. It has lists of words in
  # memory, so it is loaded once there is a password to judge.
  class JudgePassword
    # A guess takes some half a second and 256 MB, so a computer made for guessing does a thousand in
    # a second. It then takes months for as many as these.
    ENOUGH = 10_000_000_000
    # The gem takes a second and more for a very long password, and one is never easier to guess than
    # its beginning.
    JUDGED = 64

    # Whether the app has the gem. Without RubyGems, it can have it only among its files.
    def self.possible?
      return true if $LOAD_PATH.resolve_feature_path("zxcvbn")

      defined?(Gem::Specification) ? !Gem::Specification.find_by_path("zxcvbn").nil? : false
    end

    # `words` are what somebody would try first who knows whose password it is.
    def initialize(words) = @words = words.flat_map { |word| [word, *word.split] }

    def too_easy?(password)
      require "zxcvbn"
      tester = @tester ||= Zxcvbn::Tester.new
      tester.zxcvbn(password[0, JUDGED].to_s, @words)["guesses"] < ENOUGH
    end
  end
end
