# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # The application's delegate until the bakery is open. It asks what it has to only once
    # AppKit has started the app, since a question from before that takes neither the
    # keyboard nor VoiceOver.
    class Opening < Step::NSObject
      adopt :NSApplicationDelegate

      def initialize(safekeeping, memory, pieces: false)
        super()
        @safekeeping = safekeeping
        @memory = memory
        @pieces = pieces
      end

      # Somebody opened an invitation to a bakery, chose the link in a pickup's event, or did
      # something with the system's search, which started the app.
      def application(_app, user_did_accept_cloud_kit_share_with_metadata: nil, open_ur_ls: nil, continue_user_activity: nil, restoration_handler: nil)
        return @links = open_ur_ls if open_ur_ls
        return @safekeeping.go_on_with(continue_user_activity) if continue_user_activity

        @safekeeping.invited(user_did_accept_cloud_kit_share_with_metadata)
      end

      # Whatever goes wrong, somebody sees that, and not an app that runs with no window.
      def application_did_finish_launching(notification)
        app = Step::NSApplication.shared_application
        open(app, notification)
      rescue StandardError => e
        @safekeeping.give_up(e)
        app&.terminate(nil)
      ensure
        collect_again
      end

      private

      # main.rb turned the collections off. They go on in the next turn of the app, so that the window
      # shows first, and in the common modes, so that an open menu doesn't put them off.
      def collect_again
        timer = Step::NSTimer.timer_with_time_interval(0, repeats: false) { GC.enable }
        Step::NSRunLoop.main_run_loop.add_timer(timer, for_mode: Step::NSRunLoopCommonModes)
      end

      def open(app, notification)
        Office.dress(app, pieces: @pieces, help: @safekeeping.help)
        app.activate
        @safekeeping.listen_for_the_help
        news = @safekeeping.meanwhile&.then { |notice| say_so(notice) }
        house = @safekeeping.open or return app.terminate(nil)
        app.delegate = office = Office.new(house, @safekeeping.history, @memory, safekeeping: @safekeeping)
        office.application_did_finish_launching(notification)
        news&.close
        @safekeeping.invitation&.then { |invitation| office.accept(invitation) }
        @links&.then { |links| office.follow(links) }
      end

      # Shows that the bakery opens. Nothing here is drawn meanwhile, so it says that in words,
      # and has no wheel that would stand still. What opens for so long are the changes of years, so
      # Ruby collects garbage from here on.
      def say_so(notice)
        GC.enable
        words = Build.column(Build.title(notice.title), Build.explanation(notice.text, 280), spacing: 6)
        Build.news(Office::NAME, Build.fill(Step::NSView.new, words, margin: 24)).tap do |window|
          window.order_front(nil)
          # AppKit puts it on the screen as the run loop goes round.
          Step::NSRunLoop.current_run_loop.run_until_date(Step::NSDate.date_with_time_interval_since_now(0.05))
        end
      end
    end
  end
end
