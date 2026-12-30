# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "kit"
require_relative "counter"
require_relative "copies"
require_relative "inviting"
require_relative "tabs"

module Bakery
  module IOS
    # Opens the bakery that this iPhone keeps. What the window shows until then is a screen
    # that says what somebody can choose: how to begin, or what to do about a file that
    # can't be read.
    class Opening
      # In seconds.
      SOON = 0.1
      # Between two pieces of what the next opening takes. There are some hundred of these after
      # ten years, and somebody can have the app open for a glance only.
      BETWEEN = 0.01

      # `bakery` is a Bakery::Opening. The block gets the Counter once it is open.
      # `invitations` is an Invitations, or nil where the app can't share, and `help` a Helping, or nil.
      def initialize(window, bakery, invitations: nil, help: nil, &opened)
        @window = window
        @bakery = bakery
        @controller, @shown = bakery.door
        @invitations = invitations
        @help = help
        @opened = opened
        # What iCloud says can come in the middle of what it interrupts.
        @controller.when_ended { C.on_main_async { uncover { open_now } } }
      end

      # The way to the help, whatever the window shows, or nil.
      attr_reader :help

      # Opens it. With years of orders that takes seconds, so it says so first, and begins once
      # somebody can see that.
      def open
        notice = look.meanwhile or return open_now
        @window.root_view_controller = Kit.page(C::UIContentUnavailableConfiguration.loading_configuration, notice.title, notice.text)
        C::NSTimer.scheduled_timer_with_time_interval(SOON, repeats: false) { |_timer| open_now }
      end

      # Lets go of the bakery's screens, whose window is gone. What somebody has yet to hear waits for
      # the next one. A copy that is being made ends, since nobody could say where it goes.
      def let_go
        @settled = false
        @copies&.stop
        @bringing_back&.stop
        help&.let_go
        @counter&.tabs&.let_go
      end

      # Goes to the bakery of an invitation that somebody opened, which can also start the app. Whoever
      # may change it says there what the others call them.
      def accept(invitation)
        return Kit.tell(front, Named[:opening, :finish_this_first], Named[:opening, :then_open_the_invitation_to_the]) if something_to_lose?

        uncover do
          @window.root_view_controller = Kit.page(C::UIContentUnavailableConfiguration.loading_configuration, Named[:opening, :going_to_the_bakery], Named[:opening, :the_app_is_asking_icloud_to])
          @controller.accept(invitation) do
            # Both wait for a bakery that shows, which can wait for iCloud in turn.
            @unsaid = @shown.refusal
            @joined = @unsaid.nil?
            open_now
          end
        end
      end

      # The bakeries that somebody can go to, and going to one by its id.
      def places = look.places
      def go_to(id)
        @controller.go_to(id)
        open_now
      end

      # Leaves the bakery of another's that is open, for good. `before_leaving` has what to ask first.
      def before_leaving
        @controller.about_to_leave
        @shown.leaving
      end

      def leave = @controller.leave { @shown.refusal ? say(@shown.refusal) : open_now }

      # Who works in the bakery that is open, a controller and its view model, or nil where the app can't share, and what has iOS ask an
      # owner whom to invite, or nil.
      def people = @bakery.people&.then { |people| people if Kit.looked(people).shown }
      def inviting = @invitations && people&.then { |people| Inviting.new(@invitations, people, @bakery.sharing.first) }

      # The Collaboration button for the bar of a screen, or nil.
      def together(counter)
        return unless @invitations && (people = self.people)

        require_relative "together"
        Together.new(people, @invitations, counter)
      end

      # Shows the order of a notification that somebody chose. A sheet that they are filling in stays, and
      # the order is there once they are done with it.
      def show_order(id)
        tabs = @counter.tabs
        open = -> { tabs.open(id) unless tabs.place["order"] == id }
        something_to_lose? ? open.call : uncover(&open)
      end

      # Shows what a result of the system's search is of, as show_order does.
      def show_result(kind, id)
        return show_order(id) if kind == "order"

        tabs = @counter.tabs
        open = -> { kind == "customer" ? tabs.show_customer(id) : tabs.show_showpiece(id) }
        something_to_lose? ? open.call : uncover(&open)
      end

      # The copies that somebody makes and brings back, which go on whatever bakery is open, and what to
      # do when there is news of one.
      def copies = @copies ||= Copies.new(-> { front unless @bringing_back&.under_way? }) { @when_copies_change&.call }
      def when_copies_change(&block) = @when_copies_change = block

      # Whether somebody can lock one with a password, what they fill in for it, and whether they can
      # bring one back that is locked.
      def lockable? = look.lockable
      def opens_locked? = look.opens_locked
      # The third thing that this gives is what `lock` takes.
      def new_password = @bakery.new_password
      def lock(way) = copies.make(names.locked_name, locked: true) { |path| way.call(path) }

      # Whether the one that is open is theirs to copy.
      def copyable? = look.copyable

      def make_copy = copies.make(names.copy_name) { |path| @bakery.copy_to(path) }
      def before_bringing_back(copy)
        @controller.about_to_bring_back(copy.path)
        @shown.bringing_back
      end

      # Puts the copy at an NSURL in the place of the bakery, and opens that. A copy that can't be
      # read changes nothing. What somebody is asked about a bakery that can't open stays there then.
      def bring_back(copy)
        allowed = copy.start_accessing_security_scoped_resource
        was_open = look.open
        (@bringing_back = BringingBack.new(@bakery, -> { front })).start(copy.path) do |back, notice|
          copy.stop_accessing_security_scoped_resource if allowed
          open_now if back || (was_open && !look.open)
          say(notice) if notice
        end
      end

      private

      # How it stands with the bakery now, a ViewModels::Opening, and the same with what copies of today are called.
      def look
        @controller.look
        @shown
      end

      def names
        @controller.name_copies(Date.today)
        @shown
      end

      # What covers the screens of the bakery before this one stays until this one is open.
      def open_now
        @settled = false
        @controller.open
        question = @shown.question
        uncover { go_on(question) }
      end

      def say(notice) = Kit.tell(front, notice.title, notice.text, Kit.help_choice(help, notice.help))
      # Says what somebody has yet to hear: why they aren't in the bakery of an invitation, or what
      # became of one that they were in. Until the window has what it will show, an alert would go
      # with what it shows now.
      def tell_news
        return unless @settled

        @controller.hear unless @unsaid
        notice = @unsaid || @shown.word
        @unsaid = nil
        say(notice) if notice
      end

      def ask_name
        controller, people = self.people
        Kit.ask_words(front, people.ask_name, people.about_name) { |name| controller.name(name) } if people&.nameless
      end

      # The screen that nothing covers.
      def front
        front = @window.root_view_controller
        front = front.presented_view_controller while front&.presented_view_controller
        front
      end

      # Whether somebody is filling in something that would be gone with the bakery's screens.
      def something_to_lose? = [front, *front&.child_view_controllers].compact.any?(&:modal_in_presentation?)

      # Takes away whatever covers the bakery's screens, which would stay over those of the next one.
      def uncover(&)
        root = @window.root_view_controller
        root&.presented_view_controller ? root.dismiss_view_controller_animated(false, completion: -> { yield }) : yield
      end

      # Goes on once the bakery is open, or asks what to do about it.
      def go_on(question)
        question ? ask_about(question) : begin_or_go_on
      rescue StandardError => e
        ask_about_fault(e)
      end

      def ask_about(question)
        ask("exclamationmark.triangle", question) { |choice| choice == :bring_back ? pick_a_copy : go_on(answered(choice)) }
      end

      # What there is to ask after an answer, or nil once the bakery is open.
      def answered(choice)
        @controller.answer(choice)
        @shown.question
      end

      # The same after a fault.
      def ask_about_fault(error)
        @controller.fault(error)
        ask_about(@shown.question)
      end

      def pick_a_copy
        copies.choose(front, locked: opens_locked?) { |copy| bring_back(copy) }
      end

      # Shows that it looks for the owner's bakery in iCloud, for as long as that takes.
      def begin_or_go_on
        controller, sharing = @bakery.sharing
        ready = false
        controller.start do
          ready = true
          sharing.beginning ? welcome(sharing.beginning) : work
        end
        return if ready

        controller.look
        choose("icloud", sharing.news.title, sharing.news.text, { Named[:opening, :dont_wait] => -> { controller.stop_looking } }, :sharing)
        C::NSTimer.scheduled_timer_with_time_interval(sharing.longest_look, repeats: false) { |_timer| controller.stop_looking }
      end

      def welcome(text)
        @controller.welcome(text)
        ask("birthday.cake", @shown.question) do |choice|
          @controller.begin_with(choice)
          @shown.question ? ask_about(@shown.question) : work
        end
        @settled = true
        tell_news
      end

      def work
        before = @counter&.tabs
        @counter = counter
        @window.root_view_controller = Tabs.for(@counter)
        before&.let_go
        @opened.call(@counter)
        @settled = true
        @bakery.sharing.first.watch { C.on_main_async { tell_news } }
        tell_news
        @bakery.reminders.first.when_missing { C.on_main_async { say_not_here } }
        @bakery.reminders.first.when_opened { |order| show_order(order) }
        listen_to_the_search
        ask_name if @joined
        @joined = false
        @counter.tabs.get_ready
        prepare
      rescue StandardError => e
        ask_about_fault(e)
      end

      # Says that the order of a link isn't in this bakery, or with a notice, something else.
      def say_not_here(notice = nothing_of(@bakery.reminders)) = Kit.tell(@counter.tabs.front, notice.title, notice.text)

      # What to say of something that isn't in this bakery, by what it is of: the reminders, or the system's search.
      def nothing_of(pair)
        controller, shown = pair
        controller.miss(!look.places.empty?)
        shown.not_here
      end

      def listen_to_the_search
        found = @bakery.search
        search = found.first
        search.when_missing { C.on_main_async { say_not_here(nothing_of(found)) } }
        search.when_chosen { |kind, id| show_result(kind, id) }
        search.when_searched { |words| @counter.tabs.search_for(words) }
      end

      # A Counter for the bakery that is open. A block holds the variables of the method that made it,
      # so this isn't where the screens of the one before are in one.
      def counter
        history = UndoHistory.new
        Counter.new(@bakery.house(history) { |notice| Kit.tell(@counter.tabs.front, notice.title, notice.text) }, history, keeping: self)
      end

      # Has the bakery open quickly the next time. Whoever is at work has their turn between two pieces.
      def prepare
        C::NSTimer.scheduled_timer_with_time_interval(BETWEEN, repeats: true) do |timer|
          @controller.prepare
          timer.invalidate unless @shown.more_to_prepare
        end
      end

      # Asks a Question on the whole screen. The block gets what somebody chose.
      def ask(symbol, question)
        choose(symbol, question.title, question.text, question.choices.to_h { |choice| [question.name(choice), -> { yield choice }] }, question.help)
      end

      # Made here, since a block holds the variables of the method that made it, such as the page that has it.
      def self.doing(act) = ->(_action) { act.call }

      # Shows one or two choices on the whole screen, with the way to the help, or to the page about them.
      def choose(symbol, title, text, choices, topic = nil)
        page = C::UIContentUnavailableConfiguration.empty_configuration
        page.image = Kit.symbol(symbol)
        looks = [C::UIButtonConfiguration.filled_button_configuration, C::UIButtonConfiguration.plain_button_configuration]
        parts = [page.button_properties, page.secondary_button_properties]
        choices.each_with_index do |(name, act), at|
          looks[at].title = name
          at.zero? ? page.button = looks[at] : page.secondary_button = looks[at]
          parts[at].primary_action = Kit.action(name, &Opening.doing(act))
        end
        screen = Kit.page(page, title, text)
        way = Kit.help_button(help, topic)
        screen.navigation_item.right_bar_button_item = way
        @window.root_view_controller = way ? C::UINavigationController.alloc.init_with_root_view_controller(screen) : screen
      end
    end
  end
end
