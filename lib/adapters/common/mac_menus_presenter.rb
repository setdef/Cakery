# frozen_string_literal: true

require_relative "view_models"

module Bakery
  module Presenters
    # Presents the menus of the office on a Mac: what each command is called, its key, and which of them
    # somebody who may only look can't give.
    class MacMenusPresenter
      # The items that a view fills or hides, by their titles.
      PEOPLE = "People in the Bakery…"
      PLACES = "Go to Bakery"
      SERVICES = "Services"

      def people = PEOPLE
      def places = PLACES

      # The commands that change the bakery.
      CHANGES = %w[advanceOrder: togglePaid: takeCakeOut: bakeFiveMore: bakeTenMore: orderOneLikeThis: addToShowpieces: cancelOrder: delete: showFonts: putAwayDelivery: countShelf: takeOffLost: editIngredient: dropIngredient: newIngredient: editCustomer:
                   newOrderForCustomer: forgetCustomer: editFlavor: dropFlavor: newFlavor: newOrder: newOrderOnDay: putNextCakeIn: orderThisCake: editShowpiece: dropShowpiece: newShowpiece: deleteSample: putBackBeginnings:].freeze

      def changes?(act) = CHANGES.include?(act)

      # What an order can be asked to do, the same in the menu bar and wherever one shows.
      def order
        menu("Order", ["Open", "openOrder:", "o"], nil, ["Move On", "advanceOrder:", "\r"], ["Mark as Paid", "togglePaid:", "k"], nil,
             ["It’s Out", "takeCakeOut:"], ["Bake 5 More Minutes", "bakeFiveMore:"], ["Bake 10 More Minutes", "bakeTenMore:"], nil,
             ["Order One Like This", "orderOneLikeThis:", "d"], ["Add to Showpieces…", "addToShowpieces:"], ["Add to Calendar…", "addToCalendar:"], nil, ["Cancel Order", "cancelOrder:", "\b"])
      end

      def shelf
        menu("Shelf", ["Put Away Delivery…", "putAwayDelivery:", "r"], ["Count Shelf…", "countShelf:", "r", :command, :option], ["Take Off What Was Lost…", "takeOffLost:"], nil,
             ["Show Orders That Take It", "showTakers:"], ["Keep Orders That Take It in View", "keepTakers:"], nil, ["Edit Ingredient…", "editIngredient:"], ["Remove Ingredient", "dropIngredient:"])
      end

      def customer = menu("Customer", ["Edit Customer…", "editCustomer:"], ["Show Orders", "showCustomerOrders:"], ["New Order for Customer", "newOrderForCustomer:"], nil, ["Forget Customer…", "forgetCustomer:"])
      def flavor = menu("Flavor", ["Edit Flavor…", "editFlavor:"], ["Stop Baking Flavor", "dropFlavor:"])
      def day = menu("Day", ["New Order for This Day", "newOrderOnDay:"])
      def showpiece = menu("Showpiece", ["Show Large", "showOneCake:"], ["Order This Cake", "orderThisCake:"], nil, ["Edit Showpiece…", "editShowpiece:"], ["Remove Showpiece", "dropShowpiece:"])

      # What the Help menu has, once there is a help.
      def help = menu("Help", ["Help", "openHelp:", "?"], nil, ["Back", "goBack:", "["], ["Forward", "goForward:", "]"], ["Contents", "openContents:", "h", :command, :shift])
      # Only for whoever starts the app with CAKERY_PIECES=1.
      def pieces = menu("Developer", ["AppKit in This App", "showPieces:"])
      # What is likely to be of use while another app is in front.
      def dock(may_change)
        timer = ["Oven Timer", "showTimer:"]
        may_change ? menu("Cakery", ["New Order", "newOrder:"], timer) : menu("Cakery", timer)
      end

      # The menu bar. `rooms` are the parts of the office, in the order of the sidebar.
      def bar(rooms) = [app, file, edit, format, view(rooms), order, customer, kitchen, showpieces, window, menu("Help")]

      private

      def app
        menu("Cakery", ["About Cakery", "showAbout:"], nil, ["Settings…", "showSettings:", ","], ["Delete the Sample", "deleteSample:"], nil, menu(SERVICES), nil, ["Hide Cakery", "hide:", "h"],
             ["Hide Others", "hideOtherApplications:", "h", :command, :option], ["Show All", "unhideAllApplications:"], nil, ["Quit Cakery", "terminate:", "q"])
      end

      def file
        menu("File", ["New Order", "newOrder:", "n"], ["Open", "openOrder:", "o"], nil, ["Close", "performClose:", "w"], nil, ["Export…", "exportPaper:", "e"], ["Export as PDF…", "exportPdf:"],
             ["Share…", "sharePaper:"], nil, ["Copy the Bakery…", "makeCopy:"], ["Bring Back a Copy…", "bringBackCopy:"], nil, [PEOPLE, "showPeople:"], menu(PLACES), nil,
             ["Page Setup…", "setUpPage:", "p", :command, :shift], ["Print…", "printPaper:", "p"])
      end

      def edit
        find = menu("Find", ["Find Orders…", "findOrders:", "f"], ["Find by Rules", "findByRules:", "f", :command, :option], ["End Search", "endSearch:"], nil, ["Find Next", "findNext:", "g"], ["Find Previous", "findPrevious:", "g", :command, :shift])
        spelling = menu("Spelling and Grammar", ["Show Spelling and Grammar", "showGuessPanel:", ":"], ["Check Document Now", "checkSpelling:", ";"], nil, ["Check Spelling While Typing", "toggleContinuousSpellChecking:"])
        menu("Edit", ["Undo", "undo:", "z"], ["Redo", "redo:", "z", :command, :shift], nil, ["Cut", "cut:", "x"], ["Copy", "copy:", "c"], ["Paste", "paste:", "v"],
             ["Paste and Match Style", "pasteAsPlainText:", "v", :command, :option, :shift], ["Delete", "delete:"], ["Select All", "selectAll:", "a"], nil, find, spelling)
      end

      def format
        menu("Format", ["Show Fonts", "showFonts:", "t"], ["Show Colors", "orderFrontColorPanel:", "c", :command, :shift], nil,
             ["Bold", "makeBold:"], ["Italic", "makeItalic:"], ["Underline", "underline:"], nil, ["Bigger", "makeBigger:"], ["Smaller", "makeSmaller:"])
      end

      def view(rooms)
        there = rooms.each_with_index.map { |room, index| [room, "goToRoom:", index < 9 ? (index + 1).to_s : ""] }
        pages = %w[Customer Cake Payment].each_with_index.map { |page, index| [page, "showOrderPage:", (index + 1).to_s, :command, :option] }
        menu("View", ["Show Toolbar", "toggleToolbarShown:", "t", :command, :option], ["Customize Toolbar…", "runToolbarCustomizationPalette:"], nil, ["Show Sidebar", "toggleSidebar:", "s", :command, :control],
             ["Show Inspector", "toggleInspector:", "i", :command, :option], nil, *there, nil, *pages, nil, ["Zoom In", "zoomIn:", "+"], ["Zoom Out", "zoomOut:", "-"], ["Zoom to Fit", "zoomToFit:", "0"], nil,
             ["Enter Full Screen", "toggleFullScreen:", "f", :command, :control])
      end

      def kitchen = menu("Kitchen", ["Put Next Cake In", "putNextCakeIn:", "b"], nil, *shelf.items, ["New Ingredient…", "newIngredient:"], nil, ["New Flavor…", "newFlavor:"], *flavor.items, nil, *day.items)
      def showpieces = menu("Showpiece", ["New Showpiece…", "newShowpiece:"], nil, *showpiece.items)

      def window
        menu("Window", ["Minimize", "performMiniaturize:", "m"], ["Zoom", "performZoom:"], nil, ["Oven Timer", "showTimer:", "t", :command, :control], nil, ["Bring All to Front", "arrangeInFront:"])
      end

      # A Menu of items that are each a title, an act, a key, and what to hold with it when that isn't
      # Command alone.
      def menu(title, *items) = ViewModels::Menu.new(title, items.map { |item| item.is_a?(Array) ? command(*item) : item })
      def command(title, act, key = "", *holding) = ViewModels::Command.new(title:, act:, key:, holding: holding.empty? ? %i[command] : holding)
    end
  end
end
