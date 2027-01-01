# frozen_string_literal: true

module Bakery
  module ViewModels
    # How the bakery works, for its staff to change: what it is called, whether it has some of the sample, a Setting for each number of how
    # much there is time and room for, for each price, and for a rush, and what somebody should know as they change a price.
    # `privacy` is a Privacy.
    class Settings < Struct.new(:name, :sample, :work, :prices, :rush, :about_prices, :privacy)
    end

    # What setdef learns of a bakery, and the title and the address of the policy.
    class Privacy < Data.define(:text, :title, :address)
    end

    # The bakery that somebody is at work in: what it is called, whether they may change it, why not, or nil, and an order that the last change
    # was about, by its id, or nil. `missing` is what stands in the way of another order or showpiece, a Nothing, or nil.
    class AtWork < Struct.new(:name, :may_change, :why_not, :changed_order, :missing)
    end

    # A number that staff set, by its `name`: what stands before it, what it counts, the number, both as `words`, how far it goes, and by how
    # much at a time.
    class Setting < Data.define(:name, :caption, :unit, :value, :words, :lowest, :highest, :step)
    end

    # A question with a title, a text, and what somebody can choose, each by one of CHOICES. The
    # first is the likeliest. `help` is as a Notice has it.
    class Question < Data.define(:title, :text, :choices, :help)
      CHOICES = { bring_back: "Bring Back a Copy", go_on: "Go On Without", begin_anew: "Begin Empty", again: "Try Again", look_around: "Look Around", begin_empty: "Begin Empty" }.freeze

      def initialize(title:, text:, choices:, help: nil) = super

      # What a choice is called.
      def name(choice) = CHOICES.fetch(choice)
    end

    # A bakery that somebody can go to, by its id. `here` is whether it is the one that is open.
    class Place < Data.define(:id, :name, :here)
    end

    # The bakery of this device, from before it is open. `meanwhile` is a Notice for while it opens, or nil when that takes no time, `open`
    # whether it is, and `question` a Question of why it isn't, or of how to begin, or nil. `places` has a Place for each bakery to go to, or
    # none while there is nothing to choose, and `place` where it is kept, for an owner who can get there, or nil. `more_to_prepare` is whether
    # there is more to do for the next opening. `copyable` is whether somebody may copy it and bring a copy back, `lockable` whether they can
    # lock one with a password, and `opens_locked` whether they can bring back one that is locked. `copy_name` and `locked_name` are what
    # copies are called, and `password_wanted` a Notice that asks for the password of one, or nil where none locks it.
    # Each of the others is a Notice, or nil: `word` of what somebody has yet to hear of a bakery of another's, `refusal` of why they aren't in
    # one, or are still in it, `leaving` and `bringing_back` of what to ask before either, and `not_kept` of a change that was lost.
    class Opening < Struct.new(:meanwhile, :open, :question, :places, :place, :more_to_prepare, :copyable, :lockable, :opens_locked, :copy_name, :locked_name, :password_wanted, :word, :refusal, :leaving, :bringing_back, :not_kept)
    end

    # How far a copy is, from 0 to 1 and in words, with a title, whether there is `more` to do, why there is nothing to show for it, a Notice,
    # or nil, and whether another password may do.
    class Copy < Struct.new(:title, :more, :done, :words, :trouble, :wrong_password)
    end

    # The password that somebody makes up for a copy, and types twice: what they have to know before, a Notice, whether there is one to lock
    # with, what is wrong with it until then, or nil, and what to say of one that is too easy to guess, or nil.
    class NewPassword < Struct.new(:question, :complete, :why_not, :warning)
    end
  end
end
