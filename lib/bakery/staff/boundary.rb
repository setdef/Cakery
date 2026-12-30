# frozen_string_literal: true

module Bakery
  # How the system shows one kind of notification: the `group` that it stacks these in, what stands on the button for each answer
  # that somebody can give there, what it says while it hides the text, and whether it is `urgent`, so that it can't wait.
  class NotificationKind < Data.define(:group, :answers, :hidden, :urgent)
  end
end
