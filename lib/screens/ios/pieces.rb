# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module IOS
    # Where each of UIKit's views and view controllers is in the app, by Apple's name, for
    # whoever looks for one. A test compares the two lists with UIKit's headers.
    PIECES = {
      "UIActivityIndicatorView" => ["An order's photo, while another device has it", "order_facts.rb"],
      "UIActivityViewController" => ["An order: Share", "order_screen.rb"],
      "UIAlertController" => ["Handing over a cake that isn't paid, and canceling an order", "kit.rb"],
      "UIBackgroundExtensionView" => ["Cakes, on the whole screen: the counter, under the bars", "showcase.rb"],
      "UIButton" => ["An order: what comes next", "order_facts.rb"],
      "UICalendarView" => ["Calendar: the month", "calendar.rb"],
      "UICloudSharingController" => ["Your Bakery, People in the Bakery: Invite or Take Out", "inviting.rb"],
      "UICollectionReusableView" => ["Today: the title of each step, as a list has it", "order_rows.rb"],
      "UICollectionView" => ["Today: the list", "today.rb"],
      "UICollectionViewCell" => ["Cakes: each picture", "cakes.rb"],
      "UICollectionViewController" => ["Today", "today.rb"],
      "UICollectionViewListCell" => ["Today: each order", "order_rows.rb"],
      "UIColorPickerViewController" => ["An order's sheet: tap Icing", "cake_fields.rb"],
      "UIColorWell" => ["An order's sheet: Icing", "cake_fields.rb"],
      "UIContentUnavailableView" => ["Today, with no orders", "today.rb"],
      "UIControl" => ["Every button, switch, and field", "kit.rb"],
      "UIDatePicker" => ["An order's sheet: When", "order_fields.rb"],
      "UIDocumentPickerViewController" => ["An order's sheet: Photo, Choose File", "photo_choice.rb"],
      "UIFontPickerViewController" => ["An order's sheet: Font", "font_choice.rb"],
      "UIImagePickerController" => ["An order's sheet: Photo, Take Photo", "photo_choice.rb"],
      "UIImageView" => ["An order: its photo", "order_facts.rb"],
      "UIInputView" => ["An order's sheet: the bar above the message's keyboard", "message_field.rb"],
      "UIInputViewController" => ["An order's sheet: the bar above the message's keyboard", "message_field.rb"],
      "UILabel" => ["An order: whose cake it is", "order_facts.rb"],
      "UIListContentView" => ["Oven: each cake that bakes", "oven_sheet.rb"],
      "UINavigationBar" => ["Every tab: the title and its buttons", "kit.rb"],
      "UINavigationController" => ["Every tab: from a list to an order and back", "kit.rb"],
      "UIPageControl" => ["Cakes, on the whole screen: the dots", "showcase.rb"],
      "UIPageViewController" => ["Cakes, on the whole screen: swipe for the next", "showcase.rb"],
      "UIPasteControl" => ["An order's sheet: Paste, above the message's keyboard", "message_field.rb"],
      "UIRefreshControl" => ["Every list of orders: pull it down to look for changes", "looking.rb"],
      "UIPickerView" => ["Oven: how the next cake bakes", "oven_sheet.rb"],
      "UIProgressView" => ["Oven: how far each cake is", "oven_sheet.rb"],
      "UIScrollView" => ["Cakes, on the whole screen: pinch to look closer", "showcase.rb"],
      "UISearchBar" => ["Search", "search.rb"],
      "UISearchController" => ["Search", "search.rb"],
      "UISearchTextField" => ["Search: a flavor that you choose stands in the field", "search.rb"],
      "UISegmentedControl" => ["A shelf's sheet: whether something came in, or somebody counted, or it was lost", "shelf_sheet.rb"],
      "UISlider" => ["An order's sheet: Piping", "piping_row.rb"],
      "UISplitViewController" => ["Today, Calendar, Pantry, and Search on an iPad: the list beside what you open", "beside.rb"],
      "UIStackView" => ["Calendar: the month and its day", "calendar.rb"],
      "UIStepper" => ["An order's sheet: Tiers", "cake_fields.rb"],
      "UISwitch" => ["An order: Paid", "order_facts.rb"],
      "UITabBar" => ["Every tab", "tabs.rb"],
      "UITabBarController" => ["Every tab", "tabs.rb"],
      "UITableView" => ["Pantry: the shelves", "pantry_screen.rb"],
      "UITableViewCell" => ["Pantry: each shelf", "pantry_screen.rb"],
      "UITableViewController" => ["Pantry", "pantry_screen.rb"],
      "UITableViewHeaderFooterView" => ["Pantry, a shelf: what it has before and after", "shelf_sheet.rb"],
      "UITextField" => ["An order's sheet: Name, and with dots in it, the password of a copy", "order_fields.rb"],
      "UITextFormattingViewController" => ["An order's sheet: Format, for the message on the cake, above the keyboard, or in the menu of its words on an iPhone held sideways", "letter_format.rb"],
      "UITextView" => ["An order's sheet: tap the cake to type its message there", "cake_writing.rb"],
      "UIToolbar" => ["Cakes, on the whole screen: Order One Like This", "showcase.rb"],
      "UIVisualEffectView" => ["Cakes, on the whole screen: the glass with the cake's name", "showcase.rb"],
      "UIWindow" => ["The app", "ios.rb"]
    }.freeze

    # Those that the app doesn't use, each with the reason.
    LEFT_OUT = {
      "UIActionSheet" => "Apple has deprecated it. UIAlertController asks instead.",
      "UIAlertView" => "Apple has deprecated it. UIAlertController tells instead.",
      "UIArrangementViewController" => "On an iPhone held sideways, it hid the orders of the day. A UIStackView shows both.",
      "UIDocumentBrowserViewController" => "It is for apps whose work is documents. The bakery's work is orders.",
      "UIDocumentMenuViewController" => "Apple has deprecated it.",
      "UIDocumentPickerExtensionViewController" => "Apple has deprecated it.",
      "UIDocumentViewController" => "It is for apps whose work is documents.",
      "UIEventAttributionView" => "It measures taps on advertisements.",
      "UIPopoverBackgroundView" => "It replaces the look of the system's popovers.",
      "UIReferenceLibraryViewController" => "Look Up is in the menu of any text that somebody selects.",
      "UISearchContainerViewController" => "It puts a search into another screen, and Search is a tab.",
      "UIStandardTextCursorView" => "It is a part of UITextView, which has the message on a cake.",
      "UIVideoEditorController" => "An order has no video.",
      "UIWebView" => "Apple has deprecated it."
    }.freeze
  end
end
