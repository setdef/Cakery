# frozen_string_literal: true

require_relative "output"
require_relative "../cake"
require_relative "../staff/output"

module Bakery
  # What another device wrote into a field of an order or its customer, and lost there, for whoever has
  # to settle it.
  module OtherVersion
    # What each field says, by its name.
    AS_IT_IS = ->(value) { value }
    READ = {
      "message" => AS_IT_IS, "notes" => AS_IT_IS, "shape" => AS_IT_IS, "font" => AS_IT_IS, "name" => AS_IT_IS, "phone" => AS_IT_IS, "allergies" => AS_IT_IS,
      "sizes" => ->(sizes) { sizes.map(&:to_s) }, "recipes" => AS_IT_IS, "piping" => ->(level) { [level, Cake::PIPING.max] },
      "pickup" => AS_IT_IS, "rush" => AS_IT_IS, "discount" => AS_IT_IS, "fee" => AS_IT_IS, "work" => AS_IT_IS
    }.freeze
    # Those whose value no word tells.
    SEEN = %w[icing photo prices customer lettering allergy_free settled].freeze

    # The Output::Disagreement of it. `writer` is an Output::Worker, or nil.
    def self.of(writer, field, value)
      read = READ[field]
      # A later version of the app can write what this one knows nothing of. All of that is one to tell.
      return Output::Disagreement.new(writer, :unknown, "", nil) unless read || SEEN.include?(field)
      return Output::Disagreement.new(writer, :emptied, field, nil) if value.nil?

      read ? Output::Disagreement.new(writer, :wrote, field, read.call(value)) : Output::Disagreement.new(writer, :chose, field, nil)
    end
  end
end
