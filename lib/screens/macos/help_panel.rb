# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # The window of the help. AppKit lets nobody use a window while an alert waits for an answer, but for
    # a panel that says so, and turns the menus off, but for the items whose target is such a panel. So
    # this answers what the help can be asked to do.
    class HelpPanel < Step::NSPanel
      # Without it, the toolbar can't read the answer of validate_toolbar_item, and every button is off.
      adopt :NSToolbarItemValidation

      SIZE = Step::CGSize[500, 660]
      LEAST = Step::CGSize[320, 300]

      # `help` is the HelpWindow.
      def self.for(help)
        style = Step::NSWindowStyleMaskTitled | Step::NSWindowStyleMaskClosable | Step::NSWindowStyleMaskMiniaturizable | Step::NSWindowStyleMaskResizable
        alloc.init_with_content_rect(Step::CGRect[0, 0, SIZE.width, SIZE.height], style_mask: style, backing: Step::NSBackingStoreBuffered, defer: true).tap { |panel| panel.belong_to(help) }
      end

      def belong_to(help)
        @help = help
        self.background_color = Step::NSColor.text_background_color
        self.min_size = LEAST
        Build.outlives_closing(self)
        self.works_when_modal = true
        self.hides_on_deactivate = false
        self.excluded_from_windows_menu = false
        # So it stays beside an office that fills the screen.
        self.collection_behavior = Step::NSWindowCollectionBehaviorFullScreenAuxiliary
      end

      # At the edge of the screen, where it leaves the most of what it is about in view.
      def stand_beside
        screen = Step::NSScreen.main_screen&.visible_frame or return center
        self.frame_origin = Step::CGPoint[screen.origin.x + screen.size.width - frame.size.width - 20, screen.origin.y + ((screen.size.height - frame.size.height) / 2)]
      end

      def open_help(_sender) = @help.open
      def open_contents(_sender) = @help.open_contents
      def go_back(_sender) = @help.reader.go_back
      def go_forward(_sender) = @help.reader.go_forward
      # The keys that find an order in the office find words on a page here.
      def find_orders(_sender) = @help.reader.find_in_page
      def find_next(_sender) = @help.reader.find_on
      def find_previous(_sender) = @help.reader.find_on(backwards: true)
      def zoom_in(_sender) = @help.reader.larger
      def zoom_out(_sender) = @help.reader.smaller
      def zoom_to_fit(_sender) = @help.reader.usual_size
      def print_paper(_sender) = @help.reader.print
      def open_found(_sender) = @help.reader.open_found

      def validate_menu_item(item) = ours?(item.action) ? possible?(item.action) : super
      def validate_toolbar_item(item) = possible?(item.action)

      private

      OURS = %w[openHelp: openContents: goBack: goForward: findOrders: findNext: findPrevious: zoomIn: zoomOut: zoomToFit: printPaper: openFound:].freeze
      private_constant :OURS

      def ours?(action) = OURS.include?(action)

      def possible?(action)
        return true if %w[openHelp: openContents:].include?(action)

        @help.reader? && @help.reader.possible?(action)
      end
    end
  end
end
