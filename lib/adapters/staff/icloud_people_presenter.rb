# frozen_string_literal: true

require_relative "../../bakery/staff/output"
require_relative "../common/view_models"
require_relative "view_models"

module Bakery
  module Presenters
    # Has the words for how several people work in one bakery, in an app that shares through iCloud.
    class ICloudPeoplePresenter
      # What an owner has to know before they let somebody in.
      INVITING = "Whoever you invite sees all of the bakery on their devices: every order and photo, and every customer’s name, phone number, and allergies. " \
                 "You choose whether they can change it or only look. Take somebody out, and it goes from their devices. What they did stays."
      # What somebody reads who may only look, where they would look for the reason.
      LOOKING = "You can look at this bakery, and not change it. Its owner can let you change it."
      # Why an owner can't let anybody in yet, by how the sharing stands (ShareBakery::KINDS).
      NOT_YET = {
        nothing_yet: "Take your first order, or set up your bakery. Then you can invite others.", nobody: "Sign in to iCloud in the settings of this device first. The others get the bakery through it.",
        signed_out: "Sign in to iCloud again in the settings of this device first.", unreachable: "iCloud can’t be reached now. Try again once you have a network."
      }.freeze
      ALMOST = "Wait until everything is in iCloud. The others get the bakery from there."
      # What an owner has to know before they delete a bakery that others are in, or turn iCloud off.
      ENDING = "If you delete the bakery from iCloud, it goes from the others’ devices too. If you turn iCloud off for Cakery, or sign out, they keep the bakery and no longer get what you do."

      # Why somebody isn't in the bakery that they opened an invitation to, by the kinds that iCloud
      # has for that (WorkTogether::REASONS).
      NOT_IN = {
        later: "iCloud can’t be reached now. Open the invitation again in a while.", signed_out: "Sign in to iCloud in the settings of this device, and allow Cakery to use it. Then open the invitation again.",
        restricted: "Your Apple Account isn’t allowed to do this. Whoever manages the account can allow it.", gone: "The bakery’s owner has taken the invitation back, or no longer shares the bakery.",
        not_invited: "It is for somebody else, or for an address or a number that isn’t one of your Apple Account’s. Ask the bakery’s owner to invite you by one that is.",
        too_many: "As many people are in the bakery as iCloud allows. Ask its owner to take somebody out.", full: "The bakery’s owner has no room left in iCloud. Tell them, and open the invitation again after that.",
        old: "iCloud asks for a later version of the app. Update it, and open the invitation again.", disk: "This device has no room for the bakery. Make some, and open the invitation again.", yours: "The bakery is yours, so you’re in it already."
      }.freeze
      # Why an owner can't invite anybody after all, by the same kinds.
      NOT_INVITED = {
        later: "iCloud can’t be reached now. Try again in a while.", signed_out: NOT_YET.fetch(:signed_out), restricted: NOT_IN.fetch(:restricted), too_many: "As many people are in the bakery as iCloud allows. Take somebody out first.",
        full: "Your iCloud storage is full. Delete something from iCloud, or get more storage, in the settings of this device.", old: "iCloud asks for a later version of the app. Update it first."
      }.freeze
      # Why somebody hasn't left yet.
      NOT_OUT = "iCloud has to hear that you leave, and can’t be reached now. You’re still in the bakery. Try again in a while."

      # What an owner reads before they invite somebody, why that isn't possible now, by how the sharing stands, and what they have to know
      # before they end it.
      def about_inviting = INVITING
      def hindrance(kind) = NOT_YET.fetch(kind, ALMOST)
      def about_ending = ENDING
      # Why nobody was invited, by one of WorkTogether::REASONS, or by nil or another when nothing says why.
      def not_invited(why) = ViewModels::Notice.new("Nobody Was Invited", NOT_INVITED.fetch(why) { NOT_INVITED.fetch(:later) })

      def only_to_look = LOOKING
      # Why somebody isn't in the bakery of an invitation, by one of WorkTogether::REASONS.
      def not_in(why) = ViewModels::Notice.new(why == :yours ? "You Need No Invitation" : "You Aren’t in the Bakery", NOT_IN.fetch(why), :people)
      def not_out = ViewModels::Notice.new("You Haven’t Left Yet", NOT_OUT)
    end
  end
end
