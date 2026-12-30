# frozen_string_literal: true

require_relative "../../bakery/common/output"

module Bakery
  module Presenters
    # Presents why the bakery couldn't keep something, or open it.
    class ReasonsPresenter
      # What to say of whatever isn't in a form that this version of the app knows.
      LATER = "A later version of the app may have made it. If so, update the app to open it."

      # What each kind says. The %s in one is for its detail.
      SAID = {
        not_allowed: "You can look at this bakery, and not change it.",
        not_saved: "The change couldn’t be saved: %s.",
        left_closed: "An error left the bakery’s file closed. Open the bakery again.",
        not_open: "The bakery isn’t open.",
        something_there: "There is something at %s already.",
        no_copy_made: "The copy couldn’t be made: %s.",
        photo_not_saved: "The photo couldn’t be saved: %s.",
        photo_fault: "The bakery couldn’t keep it.",
        canceled: "It was canceled.",
        not_a_picture: "It isn’t a picture that the bakery can read.",
        not_loaded: "It couldn’t be loaded. A photo that is in iCloud takes a network.",
        in_use: "The bakery is open already.",
        another_comes_back: "Another copy of the app is bringing one back.",
        too_new: "A later version of the app wrote the file. Update the app to open it.",
        not_understood: "The file has something that this version of the app can’t read. #{LATER}",
        wrong_password: "The password is wrong, or the file is damaged.",
        damaged_file: "The file is damaged, or a part of it is missing.",
        locked_with_key: "That file was locked with a key, and not with a password. #{LATER}",
        not_locked: "That file isn’t a locked copy that this version of the app knows. #{LATER}",
        too_much_memory: "Opening that file takes more memory than this version of the app ever does. #{LATER}",
        no_copy_in_file: "That file has no copy of a bakery that this version of the app knows. #{LATER}",
        no_copy_in_folder: "That folder has no copy of a bakery that this version of the app knows. #{LATER}",
        copy_not_opened: "The copy couldn’t be opened: %s.",
        not_brought: "iCloud couldn’t bring it. %s",
        system: "%s",
        fault: "Something went wrong in the app."
      }.freeze

      # An Output::Reason as a sentence.
      def words(reason)
        return lines(reason.detail.to_i) if reason.kind == :damaged_lines

        format(SAID.fetch(reason.kind), reason.detail)
      end

      private

      def lines(count) = "#{count == 1 ? 'One line' : "#{count} lines"} of the bakery’s file can’t be read."
    end
  end
end
