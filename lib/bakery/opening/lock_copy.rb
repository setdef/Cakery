# frozen_string_literal: true

module Bakery
  # Somebody makes up a password for a copy, which they type twice. Nothing of it stays once the copy is being locked, or once they
  # let go of it.
  class LockCopy
    # `bakery` is an OpenBakery, and `output` answers _PasswordOutput.
    def initialize(bakery, output)
      @bakery = bakery
      @output = output
      @judge = bakery.judge_password
      let_go
    end

    attr_writer :first, :again

    # Tells `output` whether there is a password to lock with, whether the two differ already, and whether it is too easy to guess, though
    # somebody can take it all the same.
    def look
      complete = !@first.empty? && same(@first) == same(@again)
      differs = !@again.empty? && !same(@first).start_with?(same(@again))
      @output.password(complete:, differs:, easy: !@first.empty? && @judge.too_easy?(@first))
    end

    # Locks a copy at a path, and gives the CopyUnderWay.
    def call(path)
      @bakery.lock_copy(path, @first)
    ensure
      let_go
    end

    def let_go
      @first = @again = ""
      nil
    end

    private

    # Two keyboards can give one letter in two ways.
    def same(password) = password.unicode_normalize(:nfc)
  end
end
