# frozen_string_literal: true

require_relative "../../bakery/cakes/output"
require_relative "../words"

module Bakery
  module Presenters
    # Presents what the system shows for the app, outside its windows: notifications, events in a
    # calendar, and results of the search. Others can read these, so nothing here has a phone number, an
    # allergy, money, or a note.
    class ElsewherePresenter
      # What somebody can say of a cake that is done, by the answers of RunOven.
      ANSWERS = { "out" => "It’s Out", "5" => "Bake 5 More Minutes", "10" => "Bake 10 More Minutes" }.freeze
      # What the system says while it hides the text, by the group of a notification.
      HIDDEN = { "cakes" => "A cake is done.", "pickups" => "Somebody comes for a cake soon." }.freeze

      # What stands on each of some answers, by the answer.
      def answers(answers) = answers.to_h { |answer| [answer, ANSWERS.fetch(answer)] }
      def hidden(group) = HIDDEN.fetch(group)

      def cake_done = "A Cake Is Done"
      # When somebody comes, for whoever reads it `at` a time.
      def pickup_soon(pickup, at) = "Pickup #{pickup.to_date == at.to_date ? "at #{Words.time(pickup)}" : "on #{Words.pickup(pickup)}"}"
      # An Output::ToFind.
      def to_find(found) = Words.to_find(found)

      # The title of an event. Many people share a calendar with others.
      def event(found) = "Pickup: #{to_find(found)}"

      # Results of the search, each as a title, and the text under it.
      def order(customer, found, pickup, canceled)
        number = "Order #{found.label}"
        text = [(number unless customer.empty?), Words.day(pickup, this_year: nil), described(found), ("Canceled" if canceled)].compact.join(" · ")
        [customer.empty? ? number : customer, text] #: [String, String]
      end

      def customer(name) = [name, "Customer"] #: [String, String]
      def idea(name, cake) = [name, "Showpiece · #{described(cake)}"] #: [String, String]
      def page(title, summary) = [title, ["Help", summary].reject(&:empty?).join(" · ")] #: [String, String]

      private

      def described(cake) = "#{Words.size(cake)}, #{Words.list(cake.flavors)}"
    end
  end
end
