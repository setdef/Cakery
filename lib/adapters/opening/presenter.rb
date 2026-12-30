# frozen_string_literal: true

require_relative "../../bakery/opening/output"
require_relative "../common/reasons_presenter"
require_relative "../common/view_models"
require_relative "../words"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::Opening, the bakery of this device from before it is open.
    class OpeningPresenter
      # `sharing` and `people` have the words for how it is shared, and with whom, as ICloudSharingPresenter and ICloudPeoplePresenter do.
      def initialize(shown, sharing, people)
        @shown = shown
        @sharing = sharing
        @people = people
      end

      # An Output::Opening.
      def opening(opening)
        @shown.meanwhile = (ViewModels::Notice.new("Opening Your Bakery", "It has years of orders, so this takes a moment.") if opening.takes_long)
        @shown.open = opening.open
        @shown.places = opening.places.map { |one| ViewModels::Place.new(one.id, one.name, one.here) }
        @shown.place = opening.place
        @shown.copyable = opening.copyable
        @shown.lockable = opening.lockable
        @shown.opens_locked = opening.opens_locked
      end

      # An Output::Unopened, or nil.
      def unopened(trouble)
        @shown.question = trouble && cant_open(trouble)
      end

      def welcome(text)
        @shown.question = ViewModels::Question.new("Welcome to Your Bakery", text, %i[look_around begin_empty])
      end

      def prepared(more)
        @shown.more_to_prepare = more
      end

      # An Output::Word, or nil.
      def word(word)
        @shown.word = word && about(word)
      end

      # Why somebody isn't in the bakery of an invitation, by one of WorkTogether::REASONS, or nil, and whether they left one.
      def came_in(why)
        @shown.refusal = why && @people.not_in(why)
      end

      def left(left)
        @shown.refusal = left ? nil : @people.not_out
      end

      def about_to_leave(name)
        @shown.leaving = name && ViewModels::Notice.new("Leave “#{name}”?", "This device then has nothing of it any more. What you did there stays with the others. To come back, you need another invitation.")
      end

      # An Output::Reason.
      def not_kept(reason)
        @shown.not_kept = ViewModels::Notice.new("Your last change wasn’t saved.", "#{ReasonsPresenter.new.words(reason)} The bakery is as it was before.")
      end

      def copy_names(date)
        @shown.copy_name = "Bakery #{date}"
        @shown.locked_name = "Bakery #{date}.age"
      end

      # The name of a copy that a password locks, or nil.
      def password_wanted(name)
        @shown.password_wanted = name && ViewModels::Notice.new("“#{name}” Is Locked", "Enter the password that it was locked with.", :copies)
      end

      # With `comes_back`, what somebody entered since the copy was made comes back from the other devices.
      def about_to_bring_back(name, aside, comes_back)
        @shown.bringing_back = ViewModels::Notice.new("Bring back “#{name}”?", ["It takes the place of what you have now, which #{set_aside(aside)}. You can’t undo this.", *(@sharing.what_comes_back if comes_back)].join(" "), :copies)
      end

      private

      def cant_open(trouble)
        aside = set_aside(trouble.aside)
        why = ReasonsPresenter.new.words(trouble.reason)
        text, choices = case trouble.kind
                        when :damaged then ["#{why} Nothing has been changed. You can bring back a copy, or go on without #{trouble.reason.detail == 1 ? 'the change that it had' : 'the changes that they had'}. The file as it is now #{aside}.", %i[bring_back go_on]]
                        when :not_understood then ["#{why} All of it is still there, and nothing has been changed. You can also bring back a copy, or begin with an empty bakery. The file as it is now #{aside}.", %i[bring_back begin_anew]]
                        when :closed then [why, %i[again]]
                        else ["#{why} All that you entered is still there#{", in “#{trouble.place}”" if trouble.place}.", %i[again]]
                        end
        ViewModels::Question.new("The bakery can’t open.", text, choices, :cant_open)
      end

      def about(word)
        title, text = word.out ? ["You’re No Longer in “#{word.name}”", "Its owner has taken you out, or has stopped sharing it. What this device had of it is gone, and what you did there stays with the others."] : ["You Can Only Look at “#{word.name}” Now", "Its owner has changed what you may do."]
        lost = word.lost.map { |act, at| "#{act}, #{Words.pickup(at)}" }
        text += " This never got there, so tell them if it matters:\n\n#{Words.some(lost).join("\n")}" unless lost.empty?
        ViewModels::Notice.new(title, text, :people)
      end

      def set_aside(folder) = folder ? "goes into the folder “#{folder}”" : "is set aside"
    end
  end
end
