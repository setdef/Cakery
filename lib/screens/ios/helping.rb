# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "kit"

module Bakery
  module IOS
    # Shows the help beside the bakery's screens where there is room for both, as on an iPad, and
    # otherwise in a sheet over whatever somebody is doing. It has a window of its own, so what is under
    # it stays as it is, such as an order that somebody fills in, or a question that waits.
    class Helping < C::NSObject
      adopt :UIAdaptivePresentationControllerDelegate

      # In points, how wide the help is beside the screens, and what these need at the least.
      WIDTH = 380.0
      ROOM = 620.0

      # The HelpPages, once somebody has opened them.
      attr_reader :pages

      # `window` has the bakery's screens, and `help` is what Around#help gives, a controller and its view model.
      def initialize(window, help)
        super()
        @window = window
        @controller, @help = help
      end

      def there? = Kit.looked([@controller, @help]).there
      def title = @help.title
      def open? = !@surface.nil?

      # Opens the help where somebody left it, or the page about something, by one of SeeHelp::ABOUT.
      def open(topic = nil)
        return unless there?

        @controller.look_at(topic)
        go_to(topic && @help.page)
      end

      # Opens the page at a path, or the contents where there is none.
      def open_page(path)
        return unless there?

        @controller.open(path)
        go_to(@help.page)
      end

      def close
        root = @surface&.root_view_controller or return
        # The sheet goes down first.
        root.presented_view_controller ? root.dismiss_view_controller_animated(true, completion: -> { put_away }) : put_away
      end

      # Somebody pulled the sheet away.
      def presentation_controller_did_dismiss(_controller) = put_away

      # Has the help take another place where the window has got another size, as when somebody turns
      # the iPad.
      def fit
        return unless open?
        return share_the_room if beside? == @beside

        put_away
        show
      end

      # Ends it, for a window that goes.
      def let_go
        put_away
        @pages&.set_view_controllers([], animated: false)
        @pages = nil
      end

      # The window in front, for what has to be seen over all else. The block is called whenever that is
      # another one.
      def front_window = open? && !@beside ? @surface : @window
      def when_moved(&block) = @when_moved = block

      private

      # Opens the help at a page of the view models, or with nil where somebody left it.
      def go_to(page)
        require_relative "help_pages"
        @pages ||= HelpPages.for([@controller, @help]) { close }
        @pages.show(page, animated: open?) if page
        show unless open?
      end

      def room = @window.window_scene.effective_geometry.coordinate_space.bounds.size
      def beside? = room.width - WIDTH >= ROOM

      def show
        @beside = beside?
        @surface = C::UIWindow.alloc.init_with_window_scene(@window.window_scene)
        @surface.tint_color = @window.tint_color
        share_the_room
        @surface.root_view_controller = @beside ? @pages : C::UIViewController.new
        @surface.add_subview(edge) if @beside
        # Otherwise VoiceOver goes on into what the help covers.
        @surface.accessibility_view_is_modal = !@beside
        @surface.make_key_and_visible
        put_over unless @beside
        @when_moved&.call
      end

      # The bakery's screens and their sheets keep to what the help leaves them.
      def share_the_room
        size = room
        width = @beside ? WIDTH : size.width
        @surface.frame = C::CGRect[size.width - width, 0.0, width, size.height]
        @window.frame = C::CGRect[0.0, 0.0, @beside ? size.width - width : size.width, size.height]
      end

      # A line between the help and the screens beside it.
      def edge
        line = C::UIView.alloc.init_with_frame(C::CGRect[0.0, 0.0, 1.0 / @window.trait_collection.display_scale, @surface.bounds.size.height])
        line.autoresizing_mask = C::UIViewAutoresizingFlexibleHeight
        line.background_color = C::UIColor.separator_color
        line
      end

      def put_over
        @pages.modal_presentation_style = C::UIModalPresentationPageSheet
        @pages.presentation_controller.delegate = self
        @surface.root_view_controller.present_view_controller(@pages, animated: true, completion: nil)
      end

      def put_away
        surface = @surface or return
        @surface = nil
        @window.frame = C::CGRect[0.0, 0.0, room.width, room.height]
        # What is over the help goes to the other window while there is still something to take it from.
        @when_moved&.call
        surface.hidden = true
        # The pages can be in another place the next time.
        surface.root_view_controller = nil
        @window.make_key_window
      end
    end
  end
end
