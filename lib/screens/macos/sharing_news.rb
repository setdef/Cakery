# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # What an owner sees of the sharing wherever they are in the office.
    module SharingNews
      # `share` is what House#sharing gives, a controller and its view model.

      # A line at the foot of the sidebar, whose click leads to the settings.
      def self.line(share, office)
        button = button(office)
        follow(share) { |now| now.news&.then { |news| show(button, news.title, news) } }
        bar_with(button)
      end

      # The same at the top of the middle, only while there is something that somebody has to see.
      # The foot of the sidebar can be off the screen.
      def self.banner(share, office)
        button = button(office)
        bar = bar_with(button)
        follow(share) do |now|
          headline = now.headline
          news = now.news
          bar.hidden = headline.nil?
          show(button, headline, news) if headline && news
        end
        bar
      end

      def self.button(office)
        button = Step::NSButton.button_with_title("", target: office, action: :show_sharing)
        button.bordered = false
        button.image_position = Step::NSImageLeading
        button.image_hugs_title = true
        button.line_break_mode = Step::NSLineBreakByTruncatingTail
        button.set_content_compression_resistance_priority(200.0, for_orientation: Step::NSLayoutConstraintOrientationHorizontal)
        button
      end

      def self.show(button, title, news)
        button.title = title
        button.tool_tip = news.text
        button.accessibility_label = Named[:staff, :icloud_says, title]
        button.image = Build.symbol(symbol(news), "")
        button.content_tint_color = news.urgent ? Step::NSColor.system_orange_color : Step::NSColor.secondary_label_color
      end

      def self.bar_with(button)
        Step::NSSplitViewItemAccessoryViewController.new.tap { |bar| bar.view = Build.fill(Step::NSView.alloc.init_with_frame(Step::CGRect[0, 0, 170, 30]), button, margin: 7) }
      end

      def self.symbol(news) = news.urgent ? "exclamationmark.icloud" : "icloud"

      # Shows how it stands now, a ViewModels::Sharing, and each time that there is other news.
      def self.follow(share)
        show = -> { Looked.at(share).then { |now| yield now if now.news } }
        share.first.watch(&show)
        show.call
      end
    end

    # All of the news, in the settings, with the button for what they can choose.
    class SharingPane < Step::NSObject
      attr_reader :view

      # `ask` asks as ASK does, and `help` is the HelpWindow, or nil.
      def initialize(share, ask, help = nil)
        super()
        @share = share
        @ask = ask
        title = Build.title("")
        text = Build.explanation("", 400)
        button = Build.button("", self, :go_ahead)
        SharingNews.follow(share) do |now|
          news = now.news or next
          title.string_value = news.title
          text.string_value = news.text
          button.title = news.button.to_s
          button.hidden = news.button.nil?
        end
        @view = Build.height(Build.column(title, text, Build.row(*[button, help&.button(:sharing)].compact), spacing: 12), 150)
      end

      # Asks first, since nothing undoes it.
      def go_ahead(_sender)
        news = Looked.at(@share).news
        @share.first.go_ahead if news&.button && @ask.call(news.title, news.text, Named[:common, :cancel], news.button).positive?
      end
    end

    # Shows that the app looks for the owner's bakery, until iCloud answers, or somebody or the
    # clock has waited long enough.
    class LookingWindow < Step::NSObject
      # `help` is the HelpWindow, or nil.
      def initialize(share, help = nil)
        super()
        @share = share
        @help = help
      end

      # Waits until `stop`. What comes meanwhile can be the changes of years, so Ruby collects garbage
      # from here on, which main.rb turned off.
      def wait
        GC.enable
        @window = Build.news(Office::NAME, content(Looked.at(@share).news))
        limit = Step::NSTimer.timer_with_time_interval(Looked.at(@share).longest_look, repeats: false) { |_timer| @share.first.stop_looking }
        Step::NSRunLoop.main_run_loop.add_timer(limit, for_mode: Step::NSRunLoopCommonModes)
        Step::NSApplication.shared_application.run_modal_for_window(@window)
        limit.invalidate
        @window.order_out(nil)
      end

      def stop = MacOS.stop_waiting
      def stop_looking(_sender) = @share.first.stop_looking

      private

      def content(news)
        wheel = Step::NSProgressIndicator.new
        wheel.style = Step::NSProgressIndicatorStyleSpinning
        wheel.control_size = Step::NSControlSizeSmall
        wheel.start_animation(nil)
        words = Build.column(Build.title(news&.title.to_s), Build.explanation(news&.text.to_s, 300), Build.row(*[Build.button(Named[:staff, :dont_wait], self, :stop_looking), @help&.button(:sharing)].compact), spacing: 12)
        Build.fill(Step::NSView.new, Build.row(wheel, words, spacing: 16), margin: 20)
      end
    end
  end
end
