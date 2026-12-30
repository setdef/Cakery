# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # The settings: how the bakery works, what it asks for its cakes, and what the office
    # shows. What somebody changes there counts at once.
    class Settings < Step::NSObject
      # `share` and `people` each are a controller and its view model, of how the bakery is shared and of who is in it,
      # or nil, and `ask` asks as ASK does. `target` answers what somebody does about these. `help` is the HelpWindow, or nil.
      def initialize(desk, status_item, place = nil, share: nil, ask: ASK, people: nil, target: nil, help: nil)
        super()
        @desk = desk
        @controller, @settings = desk.house.settings
        @controller.look
        @status_item = status_item
        @place = place
        @entries = []
        @why_not = {} #: Hash[Step::NSTextField, String]
        @why_not.compare_by_identity
        @tabs = tabs = Panes.remembered(desk.memory)
        @missing = [
          -> { tabs.add_pane(Named[:settings, :bakery], "birthday.cake", bakery) },
          -> { tabs.add_pane(Named[:settings, :prices], "dollarsign.circle", prices) },
          -> { tabs.add_pane(Named[:settings, :office], "menubar.rectangle", office) },
          -> { add_notices },
          *([-> { add_sharing(share, ask, help) }, *([-> { add_people(people, share, target, help) }] if people)] if share && Looked.at(share).news),
          -> { make_window }
        ] #: Array[^() -> untyped]
      end

      # Blocks that each make a part of the settings, for who makes them ahead.
      def parts = @missing.map { -> { make_next } }

      # These make all that is still missing.
      def window
        make_next while @missing.any?
        @window
      end

      def tabs = window && @tabs
      def reminders = window && @reminders
      def calendar = window && @calendar

      # Shows the pane that somebody looked at last, or the one of a title.
      def show(sender, title = nil)
        window && refresh
        tabs.show_last
        tabs.show_pane(title) if title
        window.make_key_and_order_front(sender)
      end

      def window_will_return_undo_manager(_window) = @desk.history.manager
      # What somebody still types counts.
      def window_will_close(_notification) = window.make_first_responder(nil)

      def show_in_menu_bar(sender) = @status_item.shown = @desk.memory["menuBarExtra"] = sender.state == Step::NSControlStateValueOn
      def show_in_search(sender) = @desk.house.search.first.on(sender.state == Step::NSControlStateValueOn)
      def show_in_finder(sender) = Step::NSWorkspace.shared_workspace.activate_file_viewer_selecting_ur_ls([sender.url])

      private

      def make_next = @missing.shift&.call

      # What the settings say of notifications and calendars.
      def add_notices
        @reminders = RemindersPane.new(@desk.house.reminders) { @tabs.fit }
        @tabs.add_pane(Named[:settings, :notifications], "bell.badge", @reminders.view)
        return unless Looked.at(@desk.house.pickup_calendar).shown

        @calendar = CalendarPane.new(@desk.house.pickup_calendar) { @tabs.fit }.tap { |pane| @tabs.add_pane(Named[:settings, :calendar], "calendar", pane.view) }
      end

      def add_sharing(share, ask, help)
        @sharing = SharingPane.new(share, ask, help).tap { |pane| @tabs.add_pane(Named[:settings, :icloud], "icloud", pane.view) }
      end

      def add_people(people, share, target, help)
        @people = PeoplePane.new(people, share, target, help) { @tabs.fit }.tap { |pane| @tabs.add_pane(Named[:settings, :people], "person.2", pane.view) }
      end

      def make_window
        @window = window = Build.window(@tabs)
        window.style_mask = Step::NSWindowStyleMaskTitled | Step::NSWindowStyleMaskClosable
        window.autorecalculates_key_view_loop = true
        window.delegate = self
        @desk.memory.window(window, "settings")
        @desk.watch { |what| refresh if what == :orders && window.visible? }
        refresh
      end

      def refresh
        @entries.each do |entry|
          entry.enabled = @desk.at_work.may_change
          entry.refresh
        end
        @why_not.each do |note, text|
          note.string_value = @desk.at_work.why_not || text
          note.hidden = note.string_value.empty?
        end
        @tabs.fit
      end

      # Says something under the numbers of a pane, or to somebody who may only look, why these are off.
      def says(text) = Build.explanation(text, 400).tap { |note| @why_not[note] = text }

      def bakery
        name = TextField.with(width: 220)
        entry(name, show: ->(field) { field.text = @settings.name }) { |field| @controller.name(field.text) }
        Build.column(Build.form({ Named[:settings, :name] => name, **@settings.work.to_h { |setting| [setting.caption, steps(setting)] } }), says(""), spacing: 16)
      end

      def prices
        rows = @settings.prices.to_h { |setting| [setting.caption, Build.row(Build.label("$"), number(setting.name, 80, setting.caption))] }
        Build.column(Build.form({ **rows, @settings.rush.caption => steps(@settings.rush) }), says(@settings.about_prices), spacing: 16)
      end

      def office
        switch = Step::NSSwitch.new
        switch.state = @desk.memory["menuBarExtra"] ? Step::NSControlStateValueOn : Step::NSControlStateValueOff
        switch.target = self
        switch.action = :show_in_menu_bar
        search = Looked.at(@desk.house.search)
        form = Build.form({ Named[:settings, :next_pickup_in_the_menu_bar] => switch, search.title => search_switch(search), Named[:settings, :kept_in] => @place&.then { |place| kept_in(place) } }.compact)
        Build.column(form, Build.explanation(search.why_not || search.about, 400), spacing: 16)
      end

      def search_switch(search)
        switch = Step::NSSwitch.new
        switch.accessibility_label = search.title
        switch.state = search.on ? Step::NSControlStateValueOn : Step::NSControlStateValueOff
        switch.enabled = search.possible
        switch.target = self
        switch.action = :show_in_search
        switch
      end

      # Has a control show a part of the settings. The block gets it once somebody used it.
      def entry(control, show:, &change)
        @entries << Entry.new(control, now: -> { look }, show: ->(shown, _settings) { show.call(shown) }, change:)
        control
      end

      # The settings as they are now, and what a number is, by its name.
      def look
        @controller.look
        @settings
      end

      def value_of(name) = [*@settings.work, *@settings.prices, @settings.rush].find { |setting| setting.name == name }&.value

      def number(name, width, says)
        field = NumberField.numbered(width:, says:)
        entry(field, show: ->(shown) { shown.number = value_of(name) }) { |control| @controller.number(name, control.number) }
      end

      # A whole number, to type or to step through.
      def steps(setting)
        says = "#{setting.caption}, #{setting.unit}"
        stepper = Step::NSStepper.new
        stepper.min_value = setting.lowest
        stepper.max_value = setting.highest
        stepper.increment = setting.step
        stepper.value_wraps = false
        stepper.accessibility_label = says
        entry(stepper, show: ->(shown) { shown.integer_value = value_of(setting.name) }) { |control| @controller.number(setting.name, control.integer_value) }
        Build.row(number(setting.name, 50, says), stepper, Build.label(setting.unit))
      end

      # The folder with everything. A double click shows it in the Finder.
      def kept_in(place)
        path = Step::NSPathControl.new
        path.path_style = Step::NSPathStylePopUp
        path.url = Step::NSURL.file_url_with_path(place)
        path.target = self
        path.double_action = :show_in_finder
        Build.width(path, 220)
      end
    end

    # The panes of the settings, which come back to the one that somebody looked at last.
    class Panes < Step::NSTabViewController
      def self.remembered(memory)
        new.tap do |panes|
          panes.tab_style = Step::NSTabViewControllerTabStyleToolbar
          panes.memory = memory
        end
      end

      attr_accessor :memory

      def add_pane(title, symbol, view)
        controller = Pane.new
        controller.title = title
        controller.view = Build.fill(Step::NSView.new, view, margin: 24, stretch: false)
        add_tab_view_item(Step::NSTabViewItem.tab_view_item_with_view_controller(controller).tap { |item| item.image = Build.symbol(symbol, title) })
      end

      # Has the window be as high as what is in each pane.
      def fit = tab_view_items.to_a.map(&:view_controller).each { |pane| pane.preferred_content_size = Step::CGSize[480, pane.view.fitting_size.height] }

      def show_last
        @shown = true
        self.selected_tab_view_item_index = memory["settingsPane"].to_i.clamp(0, tab_view_items.count - 1)
      end

      def show_pane(title) = self.selected_tab_view_item_index = tab_view_items.to_a.index { |item| item.label == title } || 0

      def tab_view(tabs, did_select_tab_view_item:)
        super
        memory["settingsPane"] = selected_tab_view_item_index if @shown
      end
    end

    # One pane. The target of a control in it leads back to the settings, a cycle that Ruby sees only
    # through a controller of a class of its own. The settings would otherwise stay once they are closed.
    class Pane < Step::NSViewController
    end
  end
end
