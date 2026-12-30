# frozen_string_literal: true

module Bakery
  # Why the bakery couldn't do something with what it keeps: a `reason`, by its name, and the `detail` of it, which is what the system said,
  # a path, or a number, or nil. The message is for whoever looks into it. What somebody at the bakery reads is up to a presenter.
  module Explained
    attr_reader :reason, :detail

    def initialize(reason, detail = nil)
      @reason = reason
      @detail = detail
      super([reason, detail].compact.join(": "))
    end
  end

  # A change that couldn't be kept, as on a full disk. Nothing of it was.
  class NotKept < StandardError
    include Explained
  end

  # A change to a bakery that somebody may only look at.
  class NotAllowed < NotKept
    def initialize = super(:not_allowed)
  end
end
