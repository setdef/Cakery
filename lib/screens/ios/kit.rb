# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "../apple/named"

module Bakery
  module IOS
    # What the screens make many of.
    module Kit
      module_function

      # A picture from SF Symbols.
      def symbol(name) = C::UIImage.system_image_named(name)

      # What there is to see now, for whoever wants a look at it and nothing more. `pair` is a controller and its view model, as House
      # gives them, or nil for what is gone.
      def looked(pair)
        controller, shown = pair
        controller&.look
        shown
      end

      # Something to do, for a menu, a button, or a control. The block gets the UIAction.
      def action(title, symbol = nil, destructive: false, disabled: false, chosen: false, &)
        action = C::UIAction.action_with_title(title, image: symbol && symbol(symbol), identifier: nil, &)
        attributes = 0
        attributes |= C::UIMenuElementAttributesDestructive if destructive
        attributes |= C::UIMenuElementAttributesDisabled if disabled
        action.attributes = attributes
        action.state = C::UIMenuElementStateOn if chosen
        action
      end

      def menu(title, elements) = C::UIMenu.menu_with_title(title, children: elements)

      # A button of a bar, which VoiceOver reads the title of where it shows a symbol.
      def bar_button(title, symbol, &) = C::UIBarButtonItem.alloc.init_with_primary_action(action(title, symbol, &))
      def bar_menu(title, symbol, elements) = C::UIBarButtonItem.alloc.init_with_title(title, image: symbol(symbol), target: nil, action: nil, menu: menu(title, elements))

      # What a button of a screen does that leads elsewhere, by an act of Tabs#go_on. It is made here,
      # and not by the screen, since a block holds whatever made it.
      def leading(counter, act) = ->(_action) { counter.tabs.go_on(act) }

      # A button that leads to the help, or nil while there is none. `helping` is a Helping, or nil.
      def help_button(helping, topic = nil) = (bar_button(helping.title, "questionmark.circle") { helping.open(topic) } if helping&.there?)

      # Its blocks are made here for the same reason.
      def undo_button(manager)
        button = bar_button(Named[:common, :undo], "arrow.uturn.backward", &undoing(manager))
        show_undo(button, manager)
        # A screen makes this as it hears of a change, which is before the manager has been told how to
        # undo it.
        C.on_main_async { show_undo(button, manager) }
        button
      end

      def show_undo(button, manager)
        button.enabled = manager.can_undo? || manager.can_redo?
        button.accessibility_label = manager.undo_menu_item_title
        button.menu = menu("", [action(manager.undo_menu_item_title, "arrow.uturn.backward", disabled: !manager.can_undo?, &undoing(manager)),
                                action(manager.redo_menu_item_title, "arrow.uturn.forward", disabled: !manager.can_redo?, &redoing(manager))])
      end

      def undoing(manager) = ->(_action) { manager.undo }
      def redoing(manager) = ->(_action) { manager.redo }
      def space = C::UIBarButtonItem.flexible_space_item

      # Something to choose in a question.
      def choice(title, destructive: false)
        C::UIAlertAction.action_with_title(title, style: destructive ? C::UIAlertActionStyleDestructive : C::UIAlertActionStyleDefault) { |_action| yield }
      end

      # A question with its choices, each a UIAlertAction. UIKit keeps a question for as long as the block
      # of a choice leads to it, and a block holds every variable of the method that made it. So each choice
      # is made before the question, or gets a weak reference to it.
      def question(title, text, *choices, style: C::UIAlertControllerStyleAlert)
        alert = C::UIAlertController.alert_controller_with_title(title, message: text, preferred_style: style)
        choices.each { |choice| alert.add_action(choice) }
        alert
      end

      # The choice to leave it at that. A block hears of it.
      def leaving(title, &) = C::UIAlertAction.action_with_title(title, style: C::UIAlertActionStyleCancel, handler: block_given? ? ->(_action) { yield } : nil)

      # Asks which of the choices somebody meant, or none of them. The question points at
      # its source, a view or a button of a bar.
      def ask(question, source, screen, neither, *choices)
        alert = question(question, nil, *choices, leaving(neither), style: C::UIAlertControllerStyleActionSheet)
        alert.popover_presentation_controller&.source_item = source
        screen.present_view_controller(alert, animated: true, completion: nil)
      end

      # Asks for an amount of money, in dollars, which begins as `dollars`. The block gets what somebody
      # entered when they choose to go on.
      def ask_amount(screen, title, text, dollars, go_on, &go)
        ask_to_type(screen, question(title, text, leaving(Named[:common, :not_now])), go_on, for_dollars(dollars)) { |field| number_in(field)&.then(&go) }
      end

      # Asks for a word. The block gets what somebody typed when they are done.
      def ask_words(screen, title, text) = ask_to_type(screen, question(title, text, leaving(Named[:common, :cancel])), Named[:common, :done], called(title)) { |field| yield field.text.strip }

      # Asks for a password. The block gets what somebody typed, or nil when they would rather not.
      def ask_password(screen, title, text, go_on)
        ask_to_type(screen, question(title, text, leaving(Named[:common, :cancel]) { yield nil }), go_on, for_password) { |field| yield field.text }
      end

      # Puts a field into a question, which `look` gets, and asks it. The block gets the field when somebody
      # goes on.
      def ask_to_type(screen, alert, go_on, look, &go)
        alert.add_text_field_with_configuration_handler(&look)
        alert.add_action(choice(go_on, &with_field(C::WeakRef.new(alert), go)))
        screen.present_view_controller(alert, animated: true, completion: nil)
      end

      def with_field(alert, go) = -> { go.call(alert.text_fields.first_object) }
      def called(title) = ->(field) { field.accessibility_label = title }
      def for_password = ->(field) { secret(field, C::UITextContentTypePassword).accessibility_label = Named[:common, :password] }

      def for_dollars(dollars)
        lambda do |field|
          field.keyboard_type = C::UIKeyboardTypeDecimalPad
          field.text = Typed.write(dollars)
          field.accessibility_label = Named[:common, :amount_in_dollars]
        end
      end

      # Has a field show dots, and a password manager know what it is for.
      def secret(field, kind)
        field.secure_text_entry = true
        field.text_content_type = kind
        field
      end

      # A button that shows what somebody chose, and offers others in a menu. All of it shows, in as
      # many lines as that takes, since it can be what a customer is allergic to.
      def choosing
        button = C::UIButton.button_with_configuration(C::UIButtonConfiguration.plain_button_configuration, primary_action: nil)
        button.set_content_compression_resistance_priority(C::UILayoutPriorityDefaultLow, for_axis: C::UILayoutConstraintAxisHorizontal)
        button.shows_menu_as_primary_action = true
        button
      end

      # What stands in the place of a list with nothing in it, a Nothing of the view models. The
      # block gets the act that somebody chooses there.
      def unavailable(nothing, symbol: nil, &choose)
        page = nothing.waits ? C::UIContentUnavailableConfiguration.loading_configuration : C::UIContentUnavailableConfiguration.empty_configuration
        page.image = symbol(symbol) if symbol && !nothing.waits
        page.text = nothing.title
        page.secondary_text = nothing.text
        first, second = nothing.acts
        page.button, page.button_properties.primary_action = offered(C::UIButtonConfiguration.filled_button_configuration, nothing, first, choose) if first
        page.secondary_button, page.secondary_button_properties.primary_action = offered(C::UIButtonConfiguration.plain_button_configuration, nothing, second, choose) if second
        page
      end

      # A screen with nothing but a UIContentUnavailableConfiguration on it.
      def page(page, title, text)
        page.text = title
        page.secondary_text = text
        screen = C::UIViewController.new
        screen.view.background_color = C::UIColor.system_background_color
        fill(screen.view, scrolling(page))
        screen
      end

      # A view of such a page, whose buttons somebody can scroll to. As the configuration of a screen,
      # it can't scroll, and the largest text leaves them no room.
      def scrolling(page)
        view = C::UIContentUnavailableView.alloc.init_with_configuration(page)
        view.scroll_enabled = true
        view
      end

      def choosing_act(choose, act) = ->(_action) { choose.call(act) }

      def offered(look, nothing, act, choose)
        look.title = nothing.name(act)
        [look, action(nothing.name(act), &choosing_act(choose, act))]
      end

      # Says something that somebody has to know before they go on. `more` is another UIAlertAction, or nil.
      def tell(screen, title, text, more = nil)
        okay = C::UIAlertAction.action_with_title(Named[:common, :ok], style: C::UIAlertActionStyleDefault, handler: nil)
        screen.present_view_controller(question(title, text, okay, *more), animated: true, completion: nil)
      end

      # Says why something can't be, with the acts of a Nothing. The block gets the one that somebody chooses.
      def offer(screen, nothing, &choose)
        screen.present_view_controller(question(nothing.title, nothing.text, *offers(nothing, choose), leaving(nothing.acts.empty? ? Named[:common, :ok] : Named[:common, :not_now])), animated: true, completion: nil)
      end

      def offers(nothing, choose) = nothing.acts.map { |act| choice(nothing.name(act)) { choose.call(act) } }

      # What leads from an alert to the page of the help about it, for a Notice, or nil.
      def help_choice(helping, topic) = (choice(Named[:common, :help]) { helping.open(topic) } if topic && helping&.there?)

      def pad? = C::UIDevice.current_device.user_interface_idiom == C::UIUserInterfaceIdiomPad

      # Whether the app may move something on a screen. It is asked each time, since somebody can turn on
      # Reduce Motion while the app runs.
      def motion? = !C.ui_accessibility_is_reduce_motion_enabled

      # Has the rows of a table take the heights that they have now, and calls `done` then.
      def fit_rows(table, done = nil)
        fit = -> { table.perform_batch_updates(nil, completion: done) }
        motion? ? fit.call : C::UIView.perform_without_animation(&fit)
      end

      # Whether somebody chose one of the sizes for text that leave no room beside it.
      def large_text?(view) = C.ui_content_size_category_is_accessibility_category(view.trait_collection.preferred_content_size_category)

      # Has a screen send itself a message when somebody chooses another size for text.
      def follow_text_size(screen, message)
        screen.register_for_trait_changes([C::UITraitPreferredContentSizeCategory], with_action: message)
      end

      # Calls the block when somebody changes what a control has. UIKit holds the block for as long as the
      # control, and the block every variable of the method that made it. So make it in a method that
      # doesn't have the control, or neither goes.
      def on_change(control, event = C::UIControlEventValueChanged, &)
        control.add_action(C::UIAction.action_with_handler(&), for_control_events: event)
        control
      end

      # A screen with a bar for its title, where it can go on to others.
      def navigation(screen)
        controller = C::UINavigationController.alloc.init_with_root_view_controller(screen)
        controller.navigation_bar.prefers_large_titles = true
        controller
      end

      def label(text, style = C::UIFontTextStyleBody, color: C::UIColor.label_color)
        label = C::UILabel.new
        label.text = text
        label.font = C::UIFont.preferred_font_for_text_style(style)
        label.adjusts_font_for_content_size_category = true
        label.text_color = color
        label.number_of_lines = 0
        label
      end

      # The return key of one puts the keyboard away.
      def text_field(title, keyboard = C::UIKeyboardTypeDefault, field = C::UITextField.new)
        field.placeholder = title
        field.font = C::UIFont.preferred_font_for_text_style(C::UIFontTextStyleBody)
        field.adjusts_font_for_content_size_category = true
        # A long text gets smaller before its end is cut off.
        field.adjusts_font_size_to_fit_width = true
        field.minimum_font_size = 17.0
        field.clear_button_mode = C::UITextFieldViewModeWhileEditing
        field.keyboard_type = keyboard
        field.return_key_type = C::UIReturnKeyDone
        on_change(field, C::UIControlEventEditingDidEndOnExit, &nothing_more)
      end

      # Has UIKit put the keyboard away, which it does where anything hears of the return key.
      def nothing_more = ->(_action) {}

      # The keyboard has what a fraction or another unit takes, such as 1 1/2 or 8 oz.
      def number_field(keyboard = C::UIKeyboardTypeNumbersAndPunctuation, unit: nil)
        field = size(text_field("0", keyboard), width: 90.0)
        field.clear_button_mode = C::UITextFieldViewModeNever
        field.border_style = C::UITextBorderStyleRoundedRect
        field.text_alignment = C::NSTextAlignmentRight
        # Words that the keyboard suggests would take a row that an iPhone held sideways doesn't have.
        field.autocorrection_type = C::UITextAutocorrectionTypeNo
        on_change(field, C::UIControlEventEditingChanged, &showing_whether_wrong(unit))
      end

      # Has a text that isn't a number be red. It is made here, since a block made with the field
      # would hold that.
      def showing_whether_wrong(unit)
        lambda do |action|
          field = action.sender
          field.text_color = field.text.empty? || number_in(field, unit) ? C::UIColor.label_color : C::UIColor.system_red_color
        end
      end

      # The number that somebody typed, or nil for a text that isn't one.
      def number_in(field, unit = nil) = Typed.number(field.text, unit)

      def stack(views, axis: C::UILayoutConstraintAxisVertical, spacing: 8.0, alignment: C::UIStackViewAlignmentFill)
        stack = C::UIStackView.alloc.init_with_arranged_subviews(views)
        stack.axis = axis
        stack.spacing = spacing
        stack.alignment = alignment
        stack
      end

      def row(views, **) = stack(views, axis: C::UILayoutConstraintAxisHorizontal, alignment: C::UIStackViewAlignmentCenter, **)

      # Puts a view into another, from edge to edge of it or of a part of it.
      def fill(outer, inner, guide = outer, margin: 0.0)
        inner.translates_autoresizing_mask_into_constraints = false
        outer.add_subview(inner) unless inner.superview
        C::NSLayoutConstraint.activate_constraints([
          inner.top_anchor.constraint_equal_to_anchor(guide.top_anchor, constant: margin),
          inner.bottom_anchor.constraint_equal_to_anchor(guide.bottom_anchor, constant: -margin),
          inner.leading_anchor.constraint_equal_to_anchor(guide.leading_anchor, constant: margin),
          inner.trailing_anchor.constraint_equal_to_anchor(guide.trailing_anchor, constant: -margin)
        ])
        inner
      end

      def size(view, width: nil, height: nil)
        view.width_anchor.constraint_equal_to_constant(width).active = true if width
        view.height_anchor.constraint_equal_to_constant(height).active = true if height
        view
      end

      def open_settings
        C::UIApplication.shared_application.open_url(C::NSURL.url_with_string(C::UIApplicationOpenSettingsURLString), options: {}, completion_handler: nil)
      end

      # Opens a page of the web in the browser.
      def open_page(address)
        C::UIApplication.shared_application.open_url(C::NSURL.url_with_string(address), options: {}, completion_handler: nil)
      end

      # Leads somebody to where iOS has whether the app may show notifications.
      def open_notification_settings
        C::UIApplication.shared_application.open_url(C::NSURL.url_with_string(C::UIApplicationOpenNotificationSettingsURLString), options: {}, completion_handler: nil)
      end

      def color(icing) = C::UIColor.color_with_red(icing.red, green: icing.green, blue: icing.blue, alpha: 1.0)

      # The amounts of red, green, and blue in one of UIKit's colors.
      def amounts(color)
        parts = Array.new(4) { C::Pointer.new(:double) }
        color.get_red(parts[0], green: parts[1], blue: parts[2], alpha: parts[3])
        parts.first(3).map { |part| part[0] }
      end

      def date(time) = C::NSDate.date_with_time_interval_since1970(time.to_f)
      def time(date) = Time.at(date.time_interval_since1970.round)
    end
  end
end
