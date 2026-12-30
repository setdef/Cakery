# frozen_string_literal: true

require_relative "../../bakery/orders/output"
require_relative "../words"

module Bakery
  module Presenters
    # Presents what somebody should know before they promise a cake, each as a sentence or two.
    class CautionsPresenter
      # Those that are the same for every order.
      SAID = {
        bake_anew: "The cake has to be baked anew, since the order changed after the first one went into the oven. The ingredients of the first cake are used up.",
        baked_otherwise: "The cake was baked before the order changed. Bake it anew, or put the order back.",
        photo_damaged: "The photo of this order is damaged. Add it again.",
        unasked: "Nobody has asked what they are allergic to. Ask before you go on. If they are allergic to something, choose Not Now, and write it into the order."
      }.freeze
      # How to say what another device wrote into a field. The others are said as they are.
      VALUES = {
        "sizes" => ->(sizes) { "#{sizes.join(', ')} inches" }, "recipes" => ->(names) { Words.list(names) }, "allergies" => ->(names) { Words.list(names) }, "piping" => ->(piping) { Words.piping(piping.first, piping.last) },
        "pickup" => ->(time) { Words.pickup(time) }, "rush" => ->(rush) { rush ? "yes" : "no" }, "discount" => ->(cents) { Words.money(cents) }, "fee" => ->(cents) { Words.money(cents) }
      }.freeze
      # What to call a field that has another name in the book.
      CALLED = { "sizes" => "size", "recipes" => "flavor", "lettering" => "look of the message", "allergy_free" => "answer about allergies", "settled" => "answer about the cake and the allergies" }.freeze

      # `caution` is one of those in Output.
      def present(caution)
        case caution
        when Output::Disagreement then disagreement(caution)
        when Output::Namesake then "Another customer is called #{caution.name}#{", with the phone #{caution.phone}" unless caution.phone.empty?}."
        when Output::Allergy then allergy(caution)
        when Output::Doubt then doubt(caution)
        when Output::NoRecipe then "Nobody has said what a tier of #{Words.list(caution.flavors)} takes, so the pantry can’t count it."
        when Output::Crowding then "#{Words.day(caution.day)} is #{caution.over.zero? ? 'full' : "over its #{Words.tiers(caution.room)} by #{caution.over}"}."
        when Output::GoneBy then "#{Words.pickup(caution.pickup)} has gone by."
        else SAID.fetch(caution.kind)
        end
      end

      # What to ask before a cake is baked or handed over, of what there is to settle: a title, a text, and what stands on the
      # button that goes on. It is nil where there is nothing.
      def question(customer, cautions)
        return if cautions.empty?

        who = customer.strip.empty? ? "the Customer" : customer
        text = cautions.map { |caution| present(caution) }.join(" ")
        return ["Does #{who} Have Any Allergies?", text, "None, Go On"] if cautions.any? { |caution| caution.is_a?(Output::Caution) }

        ["Is This Cake Safe for #{who}?", "#{text} Talk to them first.", "It Is Settled, Go On"]
      end

      private

      def disagreement(caution)
        who = caution.writer&.then { |writer| Words.person(writer).sub(/\A\p{Ll}/, &:upcase) } || "Somebody"
        return "#{who} also changed something on another device that this version of the app can’t show. Look at the order in the latest version." if caution.did == :unknown

        called = CALLED.fetch(caution.field, caution.field)
        did = { emptied: "left the #{called} empty", chose: "chose another #{called}" }.fetch(caution.did) { "wrote “#{value(caution)}” as the #{called}" }
        "#{who} also #{did}, on another device. Enter it again as it should be."
      end

      def value(caution)
        say = VALUES[caution.field]
        say ? say.call(caution.value) : caution.value.to_s
      end

      def allergy(caution)
        dangers, found = [caution.dangers, caution.found].map { |names| Words.list(names).downcase }
        "#{who(caution)} is allergic to #{dangers}, #{dangers == found ? 'which this cake contains' : "and this cake contains #{found}"}."
      end

      def doubt(caution)
        what = caution.unsaid.empty? ? "Nobody has said whether this cake contains #{Words.list(caution.allergies, 'or').downcase}." : "Nobody has said what #{Words.list(caution.unsaid)} contains, which is in this cake."
        "#{what} Find out first, since #{who(caution)} is allergic to #{Words.list(caution.allergies).downcase}."
      end

      def who(caution) = caution.customer.strip.empty? ? "the customer" : caution.customer
    end
  end
end
