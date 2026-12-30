# frozen_string_literal: true

require_relative "../../bakery/staff/output"
require_relative "../words"
require_relative "view_models"

module Bakery
  module Presenters
    # Presents the News of how a bakery is shared, in an app that shares through iCloud. An app that shares through
    # something else has a presenter with the words for that.
    class ICloudSharingPresenter
      # By how it stands (ShareBakery::KINDS): a title, what it means, and the button where there is a
      # choice.
      WORDS = {
        looking: ["Looking for Your Bakery", "The app is asking iCloud whether you have a bakery already."],
        arriving: ["Your Bakery Is on Its Way", "%<orders>s so far.%<meanwhile>s"],
        catching_up: ["Catching Up", "Your bakery is here. What your other devices added comes in a moment."],
        nothing_yet: ["Ready to Share", "What you enter here comes to your other devices through iCloud."],
        nobody: ["On This Device Alone", "To have your bakery on your other devices too, sign in to iCloud in the settings of this device, and allow Cakery to use it."],
        unreachable: ["iCloud Can’t Be Reached", "What you enter is kept here, and comes to your other devices later."],
        leaving: ["Sharing", "%<waiting>s kept here, and not in iCloud yet."],
        shared: ["Everything Is Shared", "iCloud has all that this device has."],
        watching: ["You Can Only Look at This Bakery", "You can look at this bakery, and not change it. Its owner can let you change it."],
        ended: ["You’re No Longer in This Bakery", "Its owner has taken you out, or has stopped sharing it. What you had of it here goes."],
        stuck: ["Not Everything Can Be Shared", "%<stuck>s too large for iCloud, or refused there. It is kept on this device alone."],
        strange: ["Cakery Needs an Update", "Another device of yours has a later version of the app, and this one can’t read all that comes from there. Update the app here to get the rest."],
        old: ["Cakery Needs an Update", "iCloud asks for a later version of the app. What you enter is kept here until then."],
        full: ["Your iCloud Storage Is Full", "%<waiting>s kept here alone until there is room. Delete something from iCloud, or get more storage, in the settings of this device."],
        disk: ["This Device Is Full", "What comes from your other devices has no room here. It comes once you have made some."],
        broken: ["Sharing Has Stopped for Now", "Something went wrong. Everything is kept here, and the app tries again in a few minutes."],
        signed_out: ["Sharing Has Stopped", "Everything is kept here. Sign in to iCloud in the settings of this device, and allow Cakery to use it, to go on."],
        apart: ["You Have Another Bakery in iCloud", "It began apart from the one on this device. Put them together, and each of your devices has the orders, the customers, and the deliveries of both. You can’t undo this.", "Put Them Together"],
        stranger: ["Another Apple Account Has This Bakery", "Everything is kept here, and nothing goes to iCloud or comes from there until you sign in with that account again. Or share the bakery with the account that is signed in now.", "Share with This Account"],
        removed: ["Your Bakery Was Deleted from iCloud", "Everything is kept here, and nothing goes to iCloud unless you say so.", "Share It Again"]
      }.freeze
      # What somebody hears who has no bakery yet, and chooses how to begin.
      CHOICE = "Look around with sample orders, which you can delete later in one step, or begin with an empty book of orders."
      # What they hear too when nobody could tell whether they have one.
      UNSURE = "iCloud can’t be reached now. If you have a bakery on another device, begin with an empty book, and yours comes here later."
      # What to add before a copy takes the place of a bakery that is shared.
      COPIES = "Your bakery is in iCloud too, so what you entered since the copy was made comes back from there."

      # An Output::News.
      def present(news)
        title, text, button = WORDS.fetch(news.kind)
        meanwhile = " You can take another one meanwhile." if news.ready
        ViewModels::News.new(title.to_s, format(text.to_s, orders: Words.orders(news.orders), meanwhile: meanwhile.to_s, waiting: are(news.waiting), stuck: are(news.stuck)), button, news.urgent)
      end

      # What to ask somebody who begins, by what ShareBakery#start says.
      def beginning(choice) = [CHOICE, *(UNSURE if choice == :unsure)].join(" ")
      # What stands over the work of somebody who may only look at the bakery.
      def only_to_look = WORDS.fetch(:watching).first.to_s
      def what_comes_back = COPIES

      private

      def are(count) = count == 1 ? "1 change is" : "#{count} changes are"
    end
  end
end
