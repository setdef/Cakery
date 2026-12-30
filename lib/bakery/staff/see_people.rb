# frozen_string_literal: true

require_relative "output"
require_relative "work_together"

module Bakery
  # Somebody looks at who works in the bakery that is open.
  class SeePeople
    # `together` is a WorkTogether, and `output` answers _PeopleOutput.
    def initialize(together, output)
      @together = together
      @output = output
    end

    def look
      @output.people(Output::People.new(owner: @together.owner?, possible: @together.possible?, alone: @together.alone?, may_change: @together.may_change?, others: @together.others, hindrance: @together.hindrance, ends_for_others: @together.ends_for_others?,
                                        name: @together.name, nameless: @together.nameless?, bakery: @together.bakery, company: @together.company, place: @together.place))
    end

    # That nobody was invited after all, by why (Invitations.why), or nil when nothing says why.
    def not_invited(why) = @output.not_invited(why)
  end
end
