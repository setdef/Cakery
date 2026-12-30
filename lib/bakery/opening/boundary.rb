# frozen_string_literal: true

require_relative "../not_kept"

module Bakery
  # A file that the bakery can't open as it is. The app hasn't written to it.
  class CannotOpen < StandardError
    include Explained
  end

  # Another copy of the app has it open.
  class InUse < CannotOpen
    def initialize(reason = :in_use) = super
  end

  # A later version of the app wrote it.
  class TooNew < CannotOpen
    def initialize = super(:too_new)
  end

  # The password for it is another one. Damage to what the password opens looks the same.
  class WrongPassword < CannotOpen
    def initialize = super(:wrong_password)
  end

  # Its lines are as they were written, and reading them raised something all the same: a fault
  # of the app's, or of whatever wrote the file. `cause` has what that was.
  class NotUnderstood < CannotOpen
    def initialize = super(:not_understood)

    # Raises one in the place of anything but what says already why a file can't be opened.
    def self.guard
      yield
    rescue CannotOpen, SystemCallError
      raise
    rescue StandardError
      raise self
    end
  end

  # Lines of it aren't as they were written. `lines` has their numbers, and `changes` what
  # the others say. The `detail` is how many there are.
  class Damaged < CannotOpen
    attr_reader :lines, :changes

    def initialize(lines, changes)
      @lines = lines
      @changes = changes
      super(:damaged_lines, lines.size)
    end
  end
end
