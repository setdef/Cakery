# frozen_string_literal: true

require_relative "../not_kept"
require_relative "output"

module Bakery
  # Makes an Output::Reason of an error, for the use cases.
  module TellingReasons
    def self.of(error)
      case error
      when Explained then Output::Reason.new(kind: error.reason, detail: error.detail)
      when SystemCallError then Output::Reason.new(kind: :system, detail: error.message)
      else Output::Reason.new(kind: :fault)
      end
    end
  end
end
