# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # The application's delegate, which has the windows. A command that nothing nearer to the
    # keyboard answers comes here.
    class Office < Step::NSObject
      adopt :NSApplicationDelegate, :NSMenuItemValidation, :NSToolbarItemValidation

      NAME = "Cakery"
      # Blocks that each load the files of some classes that somebody meets later: the windows, and the
      # sheets. Whatever is of the first of them would take twice as long otherwise.
      LOADS = [-> { [OrderWindow, NewOrderWindow, Drafting, CakeView, Settings] }, -> { [Sheet, ShelfSheet, FlavorSheet, IngredientSheet] }, -> { [CustomerSheet, ShowpieceSheet, ContactFields] }].freeze
      # How often somebody looks at the clock, in seconds.
      MINUTE = 60.0

      # `takers` has each Takers that somebody has open.
      attr_reader :desk, :main_window, :order_windows, :new_orders, :takers, :status_item
      # A PickupFile, or what stands for one, so that nothing opens in somebody's calendar app.
      attr_writer :pickup_file

      # `ask` asks as ASK does.
      def initialize(house, history, memory, safekeeping: nil, ask: ASK)
        super()
        @ask = ask
        @safekeeping = safekeeping
        @desk = Desk.new(house, history, memory)
        @order_windows = []
        @new_orders = []
        @takers = []
      end

      # Gives the app its menu bar and its icon, once for as long as it runs. With `pieces`, it has a
      # menu for Rubyists. `help` is the HelpWindow, or nil.
      def self.dress(app, pieces: false, help: nil)
        app.application_icon_image = Icon.image
        Menus.install(app, pieces ? [Menus.presenter.pieces] : [])
        help&.fill(app)
      end

      # Puts the office together, without showing it, for an app that has a menu bar.
      def set_up
        app = Step::NSApplication.shared_application
        @main_window = MainWindow.new(desk, self)
        @status_item = StatusItem.new(desk) { |id| in_main_window { main_window.show_order(id) } }
        Places.offer(app, places, people: !@safekeeping&.people.nil?)
        @ahead = Ahead.new({ order: -> { OrderWindow.new(desk, self) }, new_order: -> { NewOrderWindow.new(self, Drafting.new(desk.house)) unless missing_for_draft }, settings: -> { settings } },
                           first: LOADS.first(1), once: [*main_window.unseen, *LOADS.drop(1), -> { @safekeeping&.help&.get_ready }])
      end

      def application_did_finish_launching(_notification)
        set_up
        show
        @clock = Step::NSTimer.scheduled_timer_with_time_interval(MINUTE, repeats: true) do |_timer|
          desk.work.look_at_the_clock
          share&.first&.look_again
        end
        Step::NSApplication.shared_application.register_for_remote_notifications if Looked.at(share)&.news
        @safekeeping&.when_ended { soon { open_another } }
      end

      # The settings and the oven's timer, once somebody asks for them.
      def settings = @settings ||= Settings.new(desk, status_item, @safekeeping&.place, share:, ask: @ask, people: @safekeeping&.people, target: self, help: @safekeeping&.help)
      def timer_panel = @timer_panel ||= TimerPanel.new(desk)
      # Tells somebody of what is due while they are at work here.
      def due_panel = @due_panel ||= DuePanel.new(desk.house.reminders) { |id| in_main_window { main_window.show_order(id) } }
      def timer_shown? = @timer_panel&.panel&.visible? || false

      # What the owner shares with their other devices, or nil in an office that keeps nothing.
      def share = @safekeeping&.share

      # What shows in the toolbar that others are in the bakery, or nil in an office that can't share.
      def together = @safekeeping&.together(self)

      # The bakeries that somebody can go to, or none while they were let into no other.
      def places = @safekeeping&.places.to_a

      # Another device shared something, which iCloud says with a notification that nobody sees. Or
      # somebody opened an invitation to a bakery, chose the link in a pickup's event, or did
      # something with the system's search.
      def application(_app, did_receive_remote_notification: nil, user_did_accept_cloud_kit_share_with_metadata: nil, open_ur_ls: nil, continue_user_activity: nil, restoration_handler: nil)
        return follow(open_ur_ls) if open_ur_ls
        return go_on_with(continue_user_activity) if continue_user_activity

        invitation = user_did_accept_cloud_kit_share_with_metadata
        invitation ? soon { accept(invitation) } : share&.first&.look_again(at_once: true)
      end

      # Says that the order of a link isn't in this bakery, or with a notice, something else.
      def say_not_here(notice = nothing_of(desk.house.reminders)) = @ask.call(notice.title, notice.text, Named[:common, :ok])

      # Does what somebody did with the system's search, and returns whether that was what an
      # activity says.
      def go_on_with(activity)
        controller, search = desk.house.search
        controller.go_on(activity)
        search.went_on
      end

      # Shows what a result of the search is of.
      def show_result(kind, id)
        in_main_window do
          next main_window.show_order(id) if kind == "order"

          room = kind == "customer" ? "Customers" : "Showpieces"
          main_window.go_to(room)
          kind == "customer" ? main_window.room(room).table.choose(id) : main_window.room(room).choose(id)
        end
      end

      # Shows the order that a link leads to.
      def follow(urls)
        urls.to_a.each { |url| desk.house.reminders.first.follow(url.absolute_string.to_s) }
      end

      # Somebody can also have allowed notifications meanwhile, or refused them.
      def application_did_become_active(_notification)
        share&.first&.look_again(at_once: true)
        desk.house.reminders.first.come_back
        desk.house.pickup_calendar.first.come_back
        desk.house.search.first.settle
      end

      # Shows the office as somebody left it.
      def show
        desk.select([desk.memory["order"], desk.found.lines.first&.id].find { |id| id && desk.house.there?(id) })
        desk.watch { |what| desk.memory["order"] = desk.last_selected if what == :selection }
        main_window.window.make_key_and_order_front(nil)
        main_window.begin_in_list
        open_again
        Step::NSApplication.shared_application.activate
        share&.first&.watch { soon { @safekeeping&.tell_news } }
        soon { @safekeeping&.tell_news }
        # Somebody chose a notification of an order, or a link to one, which can have started the app.
        controller, reminders = desk.house.reminders
        controller.when_missing { soon { say_not_here } }
        controller.when_opened { |id| in_main_window { main_window.show_order(id) } }
        controller.when_told do
          controller.look_at_due
          due_panel.show if @due_panel || reminders.due.any?
        end
        listen_to_the_search
        @ahead.get_ready
      end

      # The main window comes back with a click in the Dock.
      def application_should_handle_reopen(_app, has_visible_windows:)
        main_window.window.make_key_and_order_front(nil) unless has_visible_windows
        true
      end

      # What is likely to be of use while another app is in front.
      def application_dock_menu(_app) = Menus.menu(Menus.presenter.dock(desk.at_work.may_change))

      def application_supports_secure_restorable_state(_application) = true

      # Shows an order in a window of its own, or the window that it has.
      def open_window(id)
        window = order_windows.find { |one| one.id == id }
        return window.window.make_key_and_order_front(nil) if window

        order_windows << window = @ahead.take(:order).show(id)
        window.window.make_key_and_order_front(nil)
        # Otherwise a key that somebody hits as they read goes onto the cake.
        window.window.make_first_responder(nil)
        remember_windows
      end

      # Opens a window for a new order. `begun` is what somebody chose already, as House#draft
      # has it.
      def fill_in(**begun)
        missing = missing_for_draft(**begun) and return ask_for_flavor(missing) { fill_in(**begun) }

        window = @ahead.take(:new_order) { NewOrderWindow.new(self, Drafting.new(desk.house, **begun)) }.fill_in(**begun)
        new_orders << window
        window.window.make_key_and_order_front(nil)
        window.form.focus
      end

      # What the bakery lacks for a new order or showpiece, a ViewModels::Nothing, or nil. `begun` is what somebody chose already.
      def missing_for_draft(**begun)
        controller, shown = desk.house.at_work
        controller.look_for_draft(**begun)
        shown.missing
      end

      # Says that the bakery has no flavor, and does what somebody chooses about that. The block goes on
      # with what they were about to do, once there is one.
      def ask_for_flavor(missing)
        choices = missing.acts.map { |act| Nothing.button(missing, act) }
        case missing.acts[@ask.call(missing.title, missing.text, *choices, choices.empty? ? Named[:common, :ok] : Named[:common, :cancel]) || choices.size]
        when :put_back
          desk.work.put_back_beginnings
          yield
        when :new_flavor
          in_main_window do
            main_window.go_to("Recipes")
            main_window.room("Recipes").new_flavor(nil)
          end
        end
      end

      # The orders that take an ingredient, by its id, in the list that somebody has open or in another.
      def takers_of(id) = takers.find { |one| one.id == id } || Takers.new(desk, self, id).tap { |one| takers << one }

      # Notes what to open again the next time.
      def remember_windows
        desk.memory["orders open"] = order_windows.map(&:id)
        desk.memory["takers open"] = takers.select(&:kept?).map(&:id)
      end

      def closed(window)
        [order_windows, new_orders, takers].each { |windows| windows.delete(window) }
        remember_windows
      end

      def new_order(_sender) = fill_in
      # A new order for a cake like one of the showpieces, by the id of that.
      def order_showpiece(id) = fill_in(showpiece: id)

      # For the day that somebody chose in the week.
      def new_order_on_day(_sender)
        controller, shown = desk.house.plan
        controller.look
        fill_in(pickup: shown.pickup)
      end

      # An order that somebody has yet to write down would be lost, and so would a copy that isn't ready.
      def application_should_terminate(_app)
        draft_to_lose? || @safekeeping&.copy_to_lose? ? Step::NSTerminateCancel : Step::NSTerminateNow
      end

      # Moves an order on, by its id. A cake that somebody can be allergic to is baked, and one that somebody has yet to pay for is
      # handed over, only once somebody has said what is so.
      def advance(id)
        controller, question = desk.house.moving_on(id)
        return unless controller && question

        controller.advance
        ask_about_order(controller, question)
      end

      # Puts the cake of an order into the oven, by the order's id. A question about it waits until the mouse has let go of what
      # somebody dropped.
      def put_in(id)
        controller, question = desk.house.moving_on(id)
        return unless controller && question

        controller.advance
        Step.on_main_async { ask_about_order(controller, question) } if question.title
      end

      def put_next_cake_in(_sender) = desk.baking.takes.first&.then { |id| put_in(id) }

      # Forgets a customer, by their id. Asks first, since nothing undoes it. While a cake of theirs is still to come, it says
      # so instead.
      def forget(customer)
        controller, forgetting = desk.house.forgetting
        controller.look(customer)
        return if !forgetting.possible

        waits = forgetting.waits
        return @ask.call(waits.title, waits.text, Named[:common, :ok]) if waits
        return if @ask.call(forgetting.question.title, forgetting.question.text, Named[:common, :cancel], forgetting.act).zero?

        new_orders.select { |window| window.draft.customer == customer }.each { |window| window.window.close }
        controller.forget(customer)
      end

      def make_copy(_sender) = @safekeeping&.make_copy

      def bring_back_copy(_sender)
        open_another if !draft_to_lose? && @safekeeping&.bring_back
      end

      # Goes to the bakery of an invitation. Whoever may change it says there what the others call them.
      def accept(invitation)
        return if draft_to_lose?

        @safekeeping&.accept(invitation) do |joined|
          open_another
          show_people(nil) if joined && Looked.at(@safekeeping&.people)&.nameless
        end
      end

      # Goes to another bakery that somebody is in. The menu item has its id.
      def go_to_bakery(sender)
        return if sender.state == Step::NSControlStateValueOn || draft_to_lose?

        @safekeeping&.go_to(sender.represented_object)
        open_another
      end

      # Has macOS ask whom to invite, at a button.
      def invite_people(sender) = (@inviting = @safekeeping&.inviting)&.open(sender)
      def leave_bakery(_sender) = draft_to_lose? || @safekeeping&.leave { open_another }

      # Hands the event of an order's pickup, a CalendarEntry, to the Mac's calendar app.
      def add_to_calendar(entry)
        return if (@pickup_file ||= PickupFile.new).hand_over(entry)

        @ask.call(Named[:orders, :no_app_opens_calendar_events], Named[:orders, :choose_an_app_for_events], Named[:common, :ok])
      end

      # Nobody asks whether to, since Undo takes it back.
      def delete_sample(_sender) = desk.house.settings.first.delete_sample

      # From the window of an order, these lead to the main one.
      def go_to_room(sender) = in_main_window { main_window.go_to_room(sender) }
      def find_orders(sender) = in_main_window { main_window.find_orders(sender) }
      def find_by_rules(sender) = in_main_window { main_window.find_by_rules(sender) }

      # Asks for the name of a cake to show, like that of an order, in the room where it then is.
      def show_off(order)
        in_main_window do
          main_window.go_to("Showpieces")
          main_window.room("Showpieces").fill_in(like: order)
        end
      end

      # What the book lost with a damaged part of it, or somebody took away.
      def put_back_beginnings(_sender) = desk.work.put_back_beginnings

      def show_settings(sender) = settings.show(sender)
      def show_sharing(sender)
        settings.show(sender, Named[:settings, :icloud])
        share&.first&.seen
      end
      def show_people(sender) = settings.show(sender, Named[:settings, :people])

      def show_pieces(sender) = (@pieces_window ||= PiecesWindow.new).window.make_key_and_order_front(sender)

      # The menu item hides the panel again.
      def show_timer(sender) = timer_shown? ? timer_panel.panel.close : timer_panel.panel.order_front(sender)

      def show_about(_sender)
        app = Step::NSApplication.shared_application
        app.order_front_standard_about_panel_with_options({
          Step::NSAboutPanelOptionApplicationName => NAME, Step::NSAboutPanelOptionVersion => "",
          Step::NSAboutPanelOptionApplicationIcon => app.application_icon_image,
          Step::NSAboutPanelOptionCredits => credits
        })
      end

      # What is under the name in About Cakery: what the app is for, and the way to the privacy policy.
      def credits
        privacy = Looked.at(desk.house.settings).privacy
        small = { Step::NSFontAttributeName => Step::NSFont.system_font_of_size(11), Step::NSForegroundColorAttributeName => Step::NSColor.secondary_label_color }
        Step::NSMutableAttributedString.alloc.init_with_string("#{Named[:orders, :for_the_office_of_a_bakery]}\n\n#{privacy.text}\n", attributes: small).tap do |text|
          text.append_attributed_string(Step::NSAttributedString.alloc.init_with_string(privacy.title, attributes: { **small, Step::NSLinkAttributeName => Step::NSURL.url_with_string(privacy.address) }))
        end
      end

      def validate_menu_item(item)
        item.state = timer_shown? ? Step::NSControlStateValueOn : Step::NSControlStateValueOff if item.action == "showTimer:"
        # A panel or a question that waits for an answer comes first. AppKit asks the office all
        # the same, since it is no window.
        return false if Step::NSApplication.shared_application.modal_window
        return false unless desk.allows?(item.action)

        case item.action
        when "deleteSample:" then Looked.at(desk.house.settings).sample
        # The bakery's owner alone copies it.
        when "makeCopy:", "bringBackCopy:" then @safekeeping&.copyable? != false && @safekeeping&.copying.nil?
        when "putNextCakeIn:" then desk.baking.ready
        else true
        end
      end

      def validate_toolbar_item(item) = desk.allows?(item.action)

      private

      # Asks until the order has moved on, or somebody leaves it. The first button is the one that Return presses.
      def ask_about_order(controller, question)
        while question.title
          buttons = question.grave ? { nil => question.leave, **question.choices } : { **question.choices, nil => question.leave }
          said = @ask.call(question.title, question.text, *buttons.values)&.then { |place| buttons.keys[place] } or return
          controller.answer(said)
        end
      end

      def listen_to_the_search
        found = desk.house.search
        search = found.first
        search.when_missing { soon { say_not_here(nothing_of(found)) } }
        search.when_chosen { |kind, id| show_result(kind, id) }
        search.when_searched { |words| in_main_window { main_window.look_for(words) } }
      end

      # What to say of something that isn't in this bakery, by what it is of: the reminders, or the system's search.
      def nothing_of(pair)
        controller, shown = pair
        controller.miss(!places.empty?)
        shown.not_here
      end

      def in_main_window
        main_window.window.make_key_and_order_front(nil)
        yield
      end

      # Whether somebody would rather go back to an order that they have yet to write down.
      def draft_to_lose?
        window = new_orders.find { |one| one.draft.changed } or return false
        window.window.make_key_and_order_front(nil)
        @ask.call(Named[:orders, :an_order_isnt_in_the_book], Named[:orders, :what_is_lost], Named[:orders, :go_back_to_it], Named[:orders, :go_on]).zero?
      end

      # In the next turn of the app, and once no question is open: what iCloud says can come in the
      # middle of either.
      def soon(&) = Step::NSTimer.scheduled_timer_with_time_interval(0, repeats: false) { |_timer| yield }

      # Opens the bakery that somebody has just gone to.
      def open_another
        house = @safekeeping&.open or return Step::NSApplication.shared_application.terminate(nil)
        move_in(house, @safekeeping&.history)
      end

      # Shows another bakery, in windows of its own, in the place of the one before.
      def move_in(house, history)
        @ahead.let_go
        takers.dup.each(&:close)
        @timer_panel&.let_go
        [*new_orders, *order_windows, main_window, @settings, @timer_panel, @due_panel].compact.each { |one| leave(one.window) }
        @settings = @timer_panel = @due_panel = nil
        status_item.remove
        @desk = Desk.new(house, history, desk.memory)
        set_up
        show
      end

      # Only one window at a time can keep its place under a name.
      def leave(window)
        window.frame_autosave_name = ""
        window.attached_sheet&.then { |sheet| window.end_sheet(sheet) }
        window.close
      end

      # Whether the pantry has a shelf still, by its id.
      def shelf?(id)
        controller, shown = desk.house.shelf
        controller.look(id)
        !shown.name.nil?
      end

      # What somebody had open the last time, the orders behind the main window.
      def open_again
        kept = desk.memory["takers open"].to_a.select { |id| shelf?(id) }
        desk.memory["orders open"].to_a.select { |id| desk.house.there?(id) }.each { |id| open_window(id) }
        kept.each { |id| takers_of(id).keep }
        main_window.window.make_key_and_order_front(nil)
      end
    end
  end
end
