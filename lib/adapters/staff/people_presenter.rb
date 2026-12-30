# frozen_string_literal: true

require_relative "../../bakery/staff/output"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::People, who works in the bakery that is open.
    class PeoplePresenter
      # `words` has those for what the app shares through, such as an ICloudPeoplePresenter.
      def initialize(shown, words)
        @shown = shown
        @words = words
        shown.title = "People in the Bakery"
        shown.about_inviting = words.about_inviting
        shown.ask_name = "What Should the Others Call You?"
        shown.about_name = "The others see this beside the orders and the payments that you take."
      end

      # An Output::People. Everybody who is in it begins with whoever has this device.
      def people(now)
        everyone = [ViewModels::Colleague.new("You", role(now.owner, now.may_change)), *now.others.map { |one| colleague(one) }]
        @shown.shown = now.possible
        @shown.owner = now.owner
        @shown.together = !now.alone
        @shown.everyone = everyone
        @shown.spoken = "People in the Bakery, #{everyone.size}"
        @shown.invite = everyone.one? ? "Invite People" : "Invite or Take Out"
        @shown.hindrance = now.hindrance && @words.hindrance(now.hindrance)
        @shown.about_ending = (@words.about_ending if now.ends_for_others)
        @shown.bakery = now.bakery
        @shown.name = now.name
        @shown.nameable = now.may_change
        @shown.nameless = now.nameless
        @shown.company = now.company
        @shown.place = now.place
      end

      # Why nobody was invited, by one of WorkTogether::REASONS, or by nil or another when nothing says why.
      def not_invited(why)
        @shown.not_invited = @words.not_invited(why)
      end

      private

      def colleague(one) = ViewModels::Colleague.new(one.name.empty? ? "Somebody without a name yet" : one.name, role(one.owner, one.may_change))

      def role(owner, may_change)
        return "Owner" if owner

        may_change ? "Can change the bakery" : "Can only look"
      end
    end
  end
end
