# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "cake_fields"
require_relative "customer_fields"
require_relative "payment_fields"

module Bakery
  module MacOS
    # An order, to change: its customer, its cake, and what it costs, each on a tab. Above
    # them, whatever the tab, is what it comes to, what somebody should know before they
    # promise the cake, and the button that moves the order on.
    class OrderForm < Step::NSViewController
      WIDTH = 300

      # What each tab has, by its name.
      PARTS = { customer: CustomerFields, cake: CakeFields, payment: PaymentFields }.freeze

      attr_reader :tabs

      # `subject` has the `page` of the order and the `form` to show, `filling` to change it, and says when they change.
      def initialize(subject)
        @subject = subject
        @parts = {}
        super()
      end

      # The controls of a tab. They are made as somebody first goes there, since each tab has dozens.
      def fields(name) = @parts[name] ||= PARTS.fetch(name).new(@subject)

      def load_view
        @heading = Build.title("")
        @payment = Build.note("")
        @taken = Build.note("")
        @warnings = Build.column(spacing: 4)
        @next = Build.button("", nil, "advanceOrder:")
        @why_not = Build.explanation("", WIDTH - 28)
        @tabs = tab_view
        add_child_view_controller(tabs)
        words = Build.column(@heading, @payment, @taken, spacing: 2)
        # The tabs take the room below, and with no order nothing does. The words then stay at the top.
        words.set_hugging_priority(1000.0, for_orientation: Step::NSUserInterfaceLayoutOrientationVertical)
        self.view = Build.fill(Step::NSView.new, Build.column(words, @warnings, @next, @why_not, tabs.view, spacing: 10), margin: 14)
        [words, tabs.view].each { |part| part.width_anchor.constraint_equal_to_anchor(view.width_anchor, multiplier: 1, constant: -28).active = true }
        view.width_anchor.constraint_greater_than_or_equal_to_constant(WIDTH).active = true
        @subject.watch { |what| refresh if %i[orders selection photo].include?(what) }
        refresh
      end

      def refresh
        page = @subject.page
        order = page&.now
        form = @subject.form
        @heading.string_value = order ? order.heading : Named[:orders, :no_order_selected]
        @payment.string_value = order ? order.payment : ""
        show_taker(page ? page.taken_by : "")
        warnings = page&.warnings.to_a
        show_warnings(warnings)
        tell_more((order.id if order&.taken), warnings)
        show_next(order)
        show_why_not(order)
        tabs.view.hidden = order.nil?
        @waiting = PARTS.keys
        show_tab(form)
      end

      # Blocks that each make a tab that nobody has seen yet. The form itself can be unseen, as in an
      # office that somebody left in the pantry.
      def unseen = PARTS.keys.each_index.map { |place| -> { view && tabs.child_view_controllers.object_at_index(place).view.layout_subtree_if_needed } }

      # The same for the form as it first shows, whose controls take half of the time.
      def first_parts = [-> { fields(PARTS.keys.first || :customer) }, -> { view }]

      # Puts the keyboard in the first control.
      def focus = view.window&.make_first_responder(fields(:customer).first_control)
      # Shows one of the tabs, with the keyboard in it.
      def show_page(title)
        page = tabs.child_view_controllers.to_a.index { |one| one.title == title } or return
        tabs.selected_tab_view_item_index = page
        window = view.window
        window&.recalculate_key_view_loop
        window&.make_first_responder(tabs.child_view_controllers.object_at_index(page).view.next_valid_key_view)
      end

      # Says with some new warnings why the order waits, until something changes.
      def wait_for(warnings, why)
        @warnings.add_arranged_subview(Build.explanation(why, WIDTH - 28))
        announce([*warnings, why])
      end

      def show_fonts(sender) = fields(:cake).show_fonts(sender)

      private

      # Shows the order on the tab that somebody has before them. The others wait until somebody goes
      # there.
      def show_tab(form = @subject.form)
        title = PARTS.keys[tabs.selected_tab_view_item_index]
        fields(title).show(form) if @waiting&.delete(title)
      end

      # Whoever has always worked alone sees nothing of it.
      def show_taker(name)
        @taken.string_value = Named[:orders, :taken_by, name]
        @taken.hidden = name.empty?
      end

      # What comes next for the order, or why it can't. One that isn't in the book has no
      # next step yet.
      def show_next(order)
        @next.hidden = !order&.goes_on
        return if order.nil? || @next.hidden?

        @next.title = order.act.to_s
        @next.enabled = order.hindrance.nil?
        @next.tool_tip = order.hindrance
      end

      # Why nothing here can be changed, for somebody who may only look.
      def show_why_not(order)
        @why_not.string_value = order.nil? || order.may_change ? "" : order.hindrance.to_s
        @why_not.hidden = @why_not.string_value.empty?
      end

      # A symbol as well as a color, since not everybody can tell colors apart.
      def show_warnings(warnings)
        @warnings.arranged_subviews.to_a.each(&:remove_from_superview)
        @warnings.hidden = warnings.empty?
        warnings.each do |warning|
          sign = Step::NSImageView.image_view_with_image(Build.symbol("exclamationmark.triangle.fill", Named[:orders, :warning]))
          sign.content_tint_color = Step::NSColor.system_orange_color
          text = Step::NSTextField.wrapping_label_with_string(warning)
          text.preferred_max_layout_width = WIDTH - 50
          @warnings.add_arranged_subview(Build.row(sign, text, spacing: 6))
        end
      end

      # Has VoiceOver say a warning that a change to the order brought, since the keyboard is elsewhere.
      def tell_more(order, warnings)
        before, said = @told
        announce(warnings - said) if said && before == order && (warnings - said).any?
        @told = [order, warnings]
      end

      def announce(words) = MacOS.announce(Named[:orders, :above_the_tabs, words.join(" ")])

      def tab_view
        Turned.new.tap do |tabs|
          tabs.turned = -> { show_tab }
          tabs.tab_style = Step::NSTabViewControllerTabStyleSegmentedControlOnTop
          PARTS.each_key { |name| tabs.add_child_view_controller(Page.titled(Named[:orders, name]) { fields(name).view }) }
        end
      end
    end

    # A tab, whose view the block makes as somebody first goes there.
    class Page < Step::NSViewController
      def self.titled(title, &content) = new.tap { |page| (page.title = title) && page.content = content }

      attr_writer :content

      def load_view = self.view = Build.fill(Step::NSView.new, @content.call, margin: 12, stretch: false)
    end

    # Tabs that say when somebody goes to another one.
    class Turned < Step::NSTabViewController
      attr_writer :turned

      def tab_view(tabs, did_select_tab_view_item:)
        super
        @turned&.call
      end
    end
  end
end
