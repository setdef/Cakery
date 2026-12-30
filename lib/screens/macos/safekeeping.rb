# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # Asks somebody something in an alert, and gives the place of the button that they chose.
    # The first is the one that Return chooses. When that is Cancel, Return chooses none, so
    # that somebody reads what can't be undone before they choose.
    # It gives nil when something else ends the question, such as an invitation to a bakery.
    # `help` gives the alert a button that leads to the help, as HelpWindow#offer does.
    ASK = lambda { |title, text, *buttons, help: nil|
      alert = MacOS.alert(title, text, buttons)
      help&.call(alert)
      response = alert.run_modal
      buttons.index(alert.buttons.to_a.fetch(response - Step::NSAlertFirstButtonReturn).title) if response >= Step::NSAlertFirstButtonReturn
    }

    # Cancel has its place at the leading side, and Escape chooses it. Every alert is made here,
    # with the icon of the app: AppKit takes that of the bundle, which a program with no app around
    # it lacks, and shows a folder.
    # Somebody can leave it there for hours, and what they choose can be the changes of years. So it
    # ends the time without collections that main.rb began.
    def self.alert(title, text, buttons = [])
      GC.enable
      asks_first = buttons.first == Named[:common, :cancel]
      Step::NSAlert.new.tap do |alert|
        alert.icon = Step::NSApplication.shared_application.application_icon_image
        alert.message_text = title
        alert.informative_text = text
        (asks_first ? buttons.rotate : buttons).each { |button| alert.add_button_with_title(button) }
        alert.buttons.first_object.key_equivalent = "" if asks_first
      end
    end

    # Ends the wait for a modal window. AppKit looks whether to only once another event came, and no
    # event did this.
    def self.stop_waiting
      app = Step::NSApplication.shared_application
      app.stop_modal
      app.post_event(Step::NSEvent.other_event_with_type(Step::NSEventTypeApplicationDefined, location: Step::CGPoint[0, 0], modifier_flags: 0, timestamp: 0, window_number: 0, context: nil, subtype: 0, data1: 0, data2: 0), at_start: true)
    end

    # Has VoiceOver say something that others see.
    def self.announce(words)
      said = { Step::NSAccessibilityAnnouncementKey => words, Step::NSAccessibilityPriorityKey => Step::NSAccessibilityPriorityHigh }
      Step.ns_accessibility_post_notification_with_user_info(Step::NSApplication.shared_application, Step::NSAccessibilityAnnouncementRequestedNotification, said)
    end

    # Asks an owner what to do about the bakery as a whole: how to begin, what to do about a file
    # that can't be read, where a copy goes, and which one comes back.
    class Safekeeping
      # What Opening#sharing gives for the bakery that is open, a controller and its view model, and the UndoHistory of what somebody did there.
      attr_reader :share, :history

      # The invitation that somebody opened before there was a bakery to show, or nil.
      attr_reader :invitation

      # The HelpWindow, or nil.
      attr_reader :help

      # `opening` is a Bakery::Opening. `ask` asks as ASK does. `invitations` is an
      # Invitations, or nil where the app can't share.
      def initialize(opening, ask: ASK, invitations: nil, help: nil)
        @opening = opening
        @controller, @shown = opening.door
        @ask = ask
        @invitations = invitations
        @help = help
      end

      # A Notice to show while the bakery opens, or nil, and where it is kept.
      def meanwhile = look.meanwhile
      def place = look.place

      # Somebody opened an invitation as the app starts. They needn't say first how to begin a bakery
      # that they may never want.
      def invited(invitation)
        @invitation = invitation
        app = Step::NSApplication.shared_application
        app.abort_modal if app.modal_window
      end

      # Goes to the bakery of an invitation. The block gets whether they are in it once that waits for
      # `open`. Otherwise somebody hears why they aren't, and the block is called only when they have
      # yet to say how to begin theirs.
      def accept(invitation)
        first = !@invitation.nil?
        @invitation = nil
        @controller.accept(invitation) do
          notice = @shown.refusal
          say(notice) if notice
          yield notice.nil? if notice.nil? || first
        end
      end

      # Leaves the bakery of another's that is open, once somebody said yes. The block is called once
      # theirs waits for `open`.
      def leave(&)
        @controller.about_to_leave
        question = @shown.leaving or return
        @controller.leave { told(@shown.refusal, &) } if ask(question, Named[:common, :cancel], Named[:opening, :leave_bakery]) == 1
      end

      # The bakeries that somebody can go to, going to one by its id, and whether the one that is open
      # is theirs to copy.
      def places = look.places
      def go_to(id) = @controller.go_to(id)
      def copyable? = look.copyable
      # Calls the block once somebody is no longer in the bakery that is open. Then `open` theirs.
      def when_ended(&) = @controller.when_ended(&)

      # Says what somebody has yet to hear of a bakery of another's.
      def tell_news
        loop do
          @controller.hear
          say(@shown.word || break)
        end
      end

      # Who works in the bakery that is open, a controller and its view model, or nil where the app can't share.
      def people = @opening.people&.then { |people| people if Looked.at(people).shown }
      # What has macOS ask an owner whom to invite, or nil.
      def inviting = (invitations = @invitations) && people&.then { |people| Inviting.new(invitations, people, share) { |notice| say(notice) } }

      # The Collaboration button for the toolbar of an office, or nil.
      def together(office) = (invitations = @invitations) && people&.then { |people| Together.new(people, share, invitations, office) }

      # Returns the House, or nil when somebody would rather quit.
      def open
        open_or_ask && begin_or_go_on or return
        @history = UndoHistory.new(press: -> { Press.now })
        prepare
        @opening.house(history) { |notice| say(notice) }
      end

      # Says that something else went wrong as the app opened.
      def give_up(error)
        @controller.fault(error)
        @shown.question&.then { |question| ask(question, Named[:common, :quit]) }
      end

      def make_copy
        path, locked = choose_place
        return unless path

        copy = locked ? lock_copy(path) : @opening.copy_to(path)
        @copying = CopyWindow.new(copy) { copy.last.trouble&.then { |notice| say(notice) } || MacOS.announce(Named[:opening, :the_copy_is_ready]) }.open if copy
      end

      # The small window of a copy that is being made, or nil. Whoever wants another waits for it.
      def copying = (@copying if @copying&.under_way?)

      # Whether somebody would rather wait for that copy than end the app without it. Otherwise nothing
      # is left of it.
      def copy_to_lose?
        window = copying or return false
        return true if @ask.call(Named[:opening, :the_copy_isnt_ready_yet], Named[:opening, :when_you_quit_now_there_is], Named[:opening, :go_on_copying], Named[:common, :quit]).zero?

        window.stop(nil)
        false
      end

      # Puts a copy in the place of what there is, once somebody chose one and said yes. Returns
      # whether to open the bakery again.
      def bring_back
        copy = choose_copy or return
        @controller.about_to_bring_back(copy)
        return if ask(@shown.bringing_back || return, Named[:common, :cancel], Named[:opening, :bring_back_copy]).zero?

        put_back(copy)
        !look.open
      end

      # Opens a page of the help that somebody chose in the system's search, also before the bakery is
      # open, and while a question waits.
      def listen_for_the_help
        way = help
        @opening.search.first.when_help_chosen { |path| way.open_page(path) } if way&.there?
      end

      # Keeps what somebody did with the system's search, which started the app, until something can show
      # it. Returns whether that was what an activity says.
      def go_on_with(activity)
        controller, search = @opening.search
        controller.go_on(activity)
        search.went_on
      end

      private

      # How it stands with the bakery now, a ViewModels::Opening.
      def look
        @controller.look
        @shown
      end

      # In seconds, between two pieces of what the next opening takes, so that whoever is at work has
      # their turn. There are some hundred of these after ten years.
      BETWEEN = 0.01

      # Has the bakery open quickly the next time.
      def prepare
        controller, shown = @opening.door
        Step::NSTimer.scheduled_timer_with_time_interval(BETWEEN, repeats: true) do |timer|
          controller.prepare
          timer.invalidate unless shown.more_to_prepare
        end
      end

      # Says why something wasn't possible, or calls the block.
      def told(notice) = notice ? say(notice) : yield
      def say(notice) = ask(notice, Named[:common, :ok])

      # Asks a Notice or a Question. One that a page of the help is about has a button that leads there.
      # With `always`, any has a button for the help, since AppKit turns the menus off meanwhile.
      def ask(question, *buttons, always: false)
        topic = question.help
        offers = help if help&.there? && (topic || always)
        more = offers ? { help: ->(alert) { offers.offer(alert, topic) } } : {} #: Hash[Symbol, untyped]
        @ask.call(question.title, question.text, *buttons, **more)
      end

      # Asks for the password of a copy that is locked, until it is right or somebody would rather not.
      def put_back(copy)
        fetched?(copy) or return
        @controller.ask_password(copy)
        notice = @shown.password_wanted
        loop do
          password = (old_password(notice) or return) if notice
          coming = @opening.bring_back(copy, password)
          return unless CopyWindow.new(coming).wait

          trouble = coming.last.trouble or return
          return say(trouble) unless coming.last.wrong_password

          notice = trouble
        end
      end

      # Waits for a copy that has yet to come from iCloud. Returns whether it is here.
      def fetched?(copy)
        fetching = @opening.fetch(copy) or return true
        return false unless CopyWindow.new(fetching).wait

        fetching.last.trouble&.then { |notice| say(notice) }
        fetching.last.trouble.nil?
      end

      # Returns whether it is open.
      def open_or_ask
        @controller.open
        while (question = @shown.question)
          choice = choice_of(question, Named[:common, :quit]) or return false
          answer(choice)
        end
        true
      end

      # A bakery that can't open is nothing to lose, so nobody asks whether the copy may take
      # its place.
      def answer(choice)
        return @controller.answer(choice) unless choice == :bring_back

        choose_copy&.then { |copy| put_back(copy) }
        @controller.open
      end

      # What somebody chose of a Question, or nil for another button. One that asks for more has
      # an ellipsis.
      def choice_of(question, *others)
        names = question.choices.map { |choice| "#{question.name(choice)}#{'…' if choice == :bring_back}" }
        ask(question, *names, *others, always: true)&.then { |place| question.choices[place] }
      end

      # Waits for word of the owner's bakery in iCloud, which can take the place of beginning one.
      # Returns whether there is a bakery then.
      def begin_or_go_on
        share = @opening.sharing or return false
        @share = share
        looking = nil #: LookingWindow?
        words = nil #: String?
        ready = false
        controller, sharing = share
        controller.start do
          words = sharing.beginning
          ready = true
          looking&.stop
        end
        (looking = LookingWindow.new(share, help)).wait unless ready
        words ? begin_as_chosen(words) : true
      end

      def begin_as_chosen(words)
        # Whoever was in the bakery of another's hears first why they are asked about theirs.
        tell_news
        loop do
          return true if invitation

          @controller.welcome(words)
          choice = @shown.question&.then { |question| choice_of(question) } or return !invitation.nil?
          @controller.begin_with(choice)
          trouble = @shown.question or return true
          choice_of(trouble, Named[:common, :quit]) or return false
        end
      end

      # Where a copy goes, and whether a password locks it, or nil.
      def choose_place
        panel = Step::NSSavePanel.save_panel
        @controller.name_copies(Date.today)
        panel.name_field_string_value = @shown.copy_name
        panel.message = Named[:opening, :the_copy_is_a_folder]
        choice = LockChoice.new(panel, @shown.copy_name, @shown.locked_name) if look.lockable
        [panel.url&.path.to_s, choice&.locked? || false] if panel.run_modal == Step::NSModalResponseOK
      end

      # The copy on its way of one with a password, or nil when somebody would rather not.
      def lock_copy(path)
        controller, shown, lock = @opening.new_password
        return lock.call(path) if new_password(controller, shown)

        controller.let_go
        nil
      end

      # Has somebody make up a password. Returns whether they did.
      def new_password(controller, shown)
        kind = Step::NSTextContentTypeNewPassword
        question = PasswordQuestion.new(shown.question, { Named[:opening, :password] => kind, Named[:opening, :the_same_again] => kind }, Named[:opening, :lock], help:) do |first, again|
          controller.first(first)
          controller.again(again)
          controller.look
          [shown.complete, shown.why_not || shown.warning]
        end
        !question.ask.nil?
      end

      def old_password(notice) = PasswordQuestion.new(notice, { Named[:opening, :password] => Step::NSTextContentTypePassword }, Named[:opening, :open], help:) { |password| [!password.empty?, nil] }.ask&.first

      # A copy is a folder, or a file that a password locks.
      def choose_copy
        panel = panel_for_copies
        panel.url&.path if panel.run_modal == Step::NSModalResponseOK
      end

      def panel_for_copies
        locked = look.opens_locked
        Step::NSOpenPanel.open_panel.tap do |panel|
          panel.can_choose_directories = true
          panel.can_choose_files = locked
          panel.message = Named[:opening, locked ? :choose_the_folder_or_file : :choose_the_folder]
        end
      end
    end
  end
end
