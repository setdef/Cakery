# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # Where each of AppKit's views, windows, and view controllers is in the app, by Apple's
    # name, for a Rubyist who looks for one, and some that are none of these, such as a menu.
    # A test compares the two lists with AppKit's headers. The app shows them only to
    # whoever starts it with CAKERY_PIECES=1.
    PIECES = {
      "NSAlert" => ["File > New Order, then close the window with something in it", "new_order_window.rb"],
      "NSBackgroundExtensionView" => ["Showpieces, one at a time: the counter goes on under the sidebar", "one_cake.rb"],
      "NSBox" => ["An order: the bill, on Payment", "payment_fields.rb"],
      "NSBrowser" => ["By Date: years, months, days, and orders", "dates_room.rb"],
      "NSButton" => ["An order: its next step", "build.rb"],
      "NSClipView" => ["An order's window: keeps the cake in the middle", "cake_view.rb"],
      "NSCollectionView" => ["Showpieces, and the days of Week", "showpieces.rb"],
      "NSCollectionViewItem" => ["Showpieces: each cake", "showpieces.rb"],
      "NSColorPanel" => ["Format > Show Colors", "menus.rb"],
      "NSColorWell" => ["An order: Icing", "cake_fields.rb"],
      "NSComboBox" => ["An order: Name, with everybody who ordered before", "customer_fields.rb"],
      "NSComboButton" => ["An order: Take Payment", "payment_fields.rb"],
      "NSDatePicker" => ["An order: Pickup", "customer_fields.rb"],
      "NSFontPanel" => ["Format > Show Fonts", "cake_fields.rb"],
      "NSGlassEffectContainerView" => ["Showpieces, one at a time: what the glass is in", "one_cake.rb"],
      "NSGlassEffectView" => ["Showpieces, one at a time: the glass under the buttons", "one_cake.rb"],
      "NSGridView" => ["Every form", "build.rb"],
      "NSImageView" => ["An order: Photo", "photo_fields.rb"],
      "NSLevelIndicator" => ["Pantry: Level", "pantry_room.rb"],
      "NSMenu" => ["The menu bar, and the menu of each thing", "menus.rb"],
      "NSOpenPanel" => ["An order: Choose, beside Photo, then File", "photo_fields.rb"],
      "NSOutlineView" => ["The sidebar", "sidebar.rb"],
      "NSPDFPanel" => ["File > Export as PDF", "paper.rb"],
      "NSPageController" => ["Showpieces, one at a time: swipe for the next", "swiped_pages.rb"],
      "NSPageLayout" => ["File > Page Setup", "paper.rb"],
      "NSPanel" => ["Window > Oven Timer", "timer_panel.rb"],
      "NSPathControl" => ["Settings, Office: where the bakery is kept", "settings.rb"],
      "NSPopUpButton" => ["An order: Font", "cake_fields.rb"],
      "NSPopover" => ["Kitchen > Show Orders That Take It, for a shelf. Dragged off, it becomes a window", "takers.rb"],
      "NSPredicateEditor" => ["Edit > Find > Find by Rules", "orders.rb"],
      "NSPrintPanel" => ["File > Print", "paper.rb"],
      "NSProgressIndicator" => ["Oven: Progress", "oven_room.rb"],
      "NSRulerView" => ["An order's window: inches along the cake", "cake_view.rb"],
      "NSSavePanel" => ["File > Export", "paper.rb"],
      "NSScrollView" => ["Around every list, and the cake of an order's window, which zooms", "build.rb"],
      "NSSearchField" => ["The toolbar", "toolbar.rb"],
      "NSSecureTextField" => ["File > Copy the Bakery, with a password: what somebody types twice", "locked_copies.rb"],
      "NSSegmentedControl" => ["Pantry, Put Away Delivery: whether it came in, was counted, or was lost", "shelf_sheet.rb"],
      "NSSharingServicePicker" => ["File > Share", "paper.rb"],
      "NSSlider" => ["An order: Piping", "cake_fields.rb"],
      "NSSplitView" => ["The parts of the main window", "main_window.rb"],
      "NSSplitViewController" => ["The parts of the main window", "main_window.rb"],
      "NSSplitViewItemAccessoryViewController" => ["The sum under the orders", "main_window.rb"],
      "NSStackView" => ["What stands beside or under another", "build.rb"],
      "NSStatusBarButton" => ["The next pickup in the menu bar, once Settings, Office has it on", "status_item.rb"],
      "NSStepper" => ["An order: Tiers", "cake_fields.rb"],
      "NSSwitch" => ["Settings, Office: Next pickup in the menu bar", "settings.rb"],
      "NSTabViewController" => ["An order: Customer, Cake, and Payment", "order_form.rb"],
      "NSTabView" => ["The same, as NSTabViewController has it", "order_form.rb"],
      "NSTableCellView" => ["Each text in a list", "build.rb"],
      "NSTableView" => ["Every list", "thing_table.rb"],
      "NSTextField" => ["Every text of one line, to read or to type", "text_field.rb"],
      "NSTextInsertionIndicator" => ["An order's window: where somebody types on the cake", "cake_view.rb"],
      "NSTextView" => ["An order: Notes", "text_area.rb"],
      "NSTitlebarAccessoryViewController" => ["The bar with the rules of a search", "orders.rb"],
      "NSTokenField" => ["An order: Flavors, and Allergies", "picks.rb"],
      "NSToolbar" => ["The main window, and that of an order", "toolbar.rb"]
    }.freeze

    # Those that the app doesn't use by themselves, each with the reason.
    LEFT_OUT = {
      "NSControl" => "It is only what buttons and fields have in common.",
      "NSForm" => "Apple has deprecated it. NSGridView arranges a form.",
      "NSMatrix" => "Apple has deprecated it.",
      "NSOpenGLView" => "Apple has deprecated it.",
      "NSRuleEditor" => "Its subclass NSPredicateEditor has the rules of a search. The baking has three parts with a menu each, which are quicker to read than rows of rules.",
      "NSScroller" => "NSScrollView makes and moves its scrollers.",
      "NSScrubber" => "It is for the Touch Bar, which few Macs have.",
      "NSScrubberArrangedView" => "It is a part of NSScrubber.",
      "NSScrubberImageItemView" => "It is a part of NSScrubber.",
      "NSScrubberItemView" => "It is a part of NSScrubber.",
      "NSScrubberSelectionView" => "It is a part of NSScrubber.",
      "NSScrubberTextItemView" => "It is a part of NSScrubber.",
      "NSTableHeaderView" => "NSTableView makes the one that it shows.",
      "NSTableRowView" => "NSTableView makes one for each row.",
      "NSText" => "It is only what NSTextView is built on.",
      "NSVisualEffectView" => "The sidebar, the panels, and the bars bring their material."
    }.freeze

    # A window with both lists, for whoever learns AppKit from this app.
    class PiecesWindow
      Piece = Data.define(:id, :place, :file)

      attr_reader :window, :table

      def initialize
        pieces = [*PIECES.map { |name, (place, file)| Piece.new(name, place, file) }, *LEFT_OUT.map { |name, reason| Piece.new(name, "Left out. #{reason}", "") }]
        @table = ThingTable.showing(columns, opens: "", menu: nil) { pieces }
        page = Step::NSViewController.new
        page.view = Build.fill(Step::NSView.new, table.surface)
        table.refresh
        @window = Build.window(page)
        window.title = "AppKit in This App"
        window.content_size = Step::CGSize[900, 600]
        window.center
      end

      private

      def columns
        [Column.new("name", "Piece", 260, ->(piece) { piece.id }), Column.new("place", "Where", 440, ->(piece) { piece.place }), Column.new("file", "Code", 150, ->(piece) { piece.file })]
      end
    end
  end
end
