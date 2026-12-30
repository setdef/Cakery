# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

Step.framework("WebKit")

module Bakery
  module MacOS
    # What is in the window of the help: a page, or what a search found, and the toolbar over it.
    class HelpReader < Step::NSObject
      adopt :WKNavigationDelegate, :NSToolbarDelegate, :NSSearchFieldDelegate

      SPACE = Step::NSToolbarFlexibleSpaceItemIdentifier
      ITEMS = ["way", "contents", SPACE, "search"].freeze
      # How large the letters can be, against the usual size.
      SIZES = [0.75, 0.85, 1.0, 1.15, 1.3, 1.5, 1.75, 2.0, 2.5, 3.0].freeze
      # What an action takes that isn't always there.
      ONLY_WHERE = { "goBack:" => :can_go_back, "goForward:" => :can_go_forward }.freeze

      attr_reader :web, :results, :find_bar, :search

      # `help` is as the HelpWindow has it, `panel` the window, and `memory` a Memory.
      def initialize(help, panel, memory)
        super()
        @controller, @help = help
        @panel = panel
        @memory = memory
        @folder = File.realpath(Looked.at(help).folder)
        @web = make_web
        @found = [] #: Array[ViewModels::HelpPage]
        @results = make_results
        @find_bar = FindBar.new(-> { @panel.make_first_responder(web) }) { |words, backwards| look_for(words, backwards) }
        fill
      end

      # What opens a link that leads out of the help.
      attr_writer :outside

      def outside = @outside ||= Step::NSWorkspace.shared_workspace

      # The page that shows, or nil before the first is there.
      def page
        path = web.url&.then { |url| within(url) } or return
        @controller.find(path)
        @help.page
      end

      # Shows a HelpPage of the view models, or with nil the one that somebody left.
      def show(page)
        return if page.nil? && web.url
        return end_search if page && page == self.page

        unless page
          @controller.open(@memory["help page"].to_s)
          page = @help.page or return
        end
        end_search
        web.load_file_url(Step::NSURL.file_url_with_path(File.join(@folder, page.path)), allowing_read_access_to_url: Step::NSURL.file_url_with_path(@folder, is_directory: true))
      end

      def go_back = go { web.go_back }
      def go_forward = go { web.go_forward }

      # Shows the pages with these words, or the page again without any.
      def look_up(words)
        @controller.look_up(words)
        @found = @help.pages
        asked = !words.strip.empty?
        results.refresh
        results.choose(@found.first.id) if @found.any?
        @surface.hidden = !asked
        web.hidden = asked || !@seen
      end

      def search_for(words)
        search.string_value = words
        look_up(words)
        @panel.make_first_responder(search)
      end

      # Opens the page that is selected among those found.
      def open_found = results.chosen&.then { |page| show(page) }

      def find_in_page
        end_search
        find_bar.show
        @panel.make_first_responder(find_bar.field)
      end

      def find_on(backwards: false) = find_bar.find(backwards:)

      def larger = resize(SIZES.find { |size| size > web.page_zoom + 0.01 })
      def smaller = resize(SIZES.reverse.find { |size| size < web.page_zoom - 0.01 })
      def usual_size = resize(1.0)

      # The panel for it opens over the help.
      def print
        info = Step::NSPrintInfo.shared_print_info.copy
        operation = web.print_operation_with_print_info(info)
        # WebKit gives a view without a size, and prints nothing then.
        operation.view&.frame = Step::CGRect[0, 0, info.paper_size.width, info.paper_size.height]
        operation.run_operation_modal_for_window(@panel, delegate: nil, did_run_selector: nil, context_info: nil)
      end

      def possible?(action)
        return web.public_send(ONLY_WHERE.fetch(action)) if ONLY_WHERE.key?(action)
        return !find_bar.words.empty? if %w[findNext: findPrevious:].include?(action)
        return web.page_zoom < SIZES.last if action == "zoomIn:"
        return web.page_zoom > SIZES.first if action == "zoomOut:"

        action != "openFound:" || !results.chosen.nil?
      end

      # The other methods of the protocol that matter here start with webView: too, so in Ruby they are one.
      def web_view(_web, decide_policy_for_navigation_action: nil, decision_handler: nil, did_finish_navigation: :none)
        return shown unless did_finish_navigation == :none

        url = decide_policy_for_navigation_action.request.url
        here = !within(url).nil?
        outside.open_url(url) if !here && decide_policy_for_navigation_action.navigation_type == Step::WKNavigationTypeLinkActivated && !url.file_url?
        decision_handler.call(here ? Step::WKNavigationActionPolicyAllow : Step::WKNavigationActionPolicyCancel)
      end

      # macOS can end what shows the page, and leaves it empty.
      def web_view_web_content_process_did_terminate(_web) = web.reload

      def toolbar_default_item_identifiers(_toolbar) = ITEMS
      def toolbar_allowed_item_identifiers(_toolbar) = ITEMS

      def toolbar(_toolbar, item_for_item_identifier:, will_be_inserted_into_toolbar:)
        case item_for_item_identifier
        when "way" then way
        when "contents" then button("contents", Named[:help, :contents], "list.bullet", "openContents:")
        when "search" then Step::NSSearchToolbarItem.alloc.init_with_item_identifier("search").tap { |item| item.search_field = search }
        end
      end

      # The pages change under the search as somebody types.
      def control_text_did_change(_notification) = look_up(search.string_value.to_s)

      # Return opens the likeliest page, the arrow leads to the others, and Escape to the page again.
      def control(_field, text_view:, do_command_by_selector:)
        case do_command_by_selector
        when "insertNewline:" then open_found
        when "moveDown:" then @panel.make_first_responder(results) if @found.any?
        when "cancelOperation:" then end_search
        else return false
        end
        true
      end

      private

      # The path in the help of a file that a link leads to, or nil for all else.
      def within(url)
        path = File.expand_path(url.path.to_s) if url.file_url?
        path.delete_prefix("#{@folder}/") if path&.start_with?("#{@folder}/")
      end

      def go
        end_search
        yield
      end

      def end_search
        search.string_value = ""
        look_up("")
        @panel.make_first_responder(web)
      end

      # Until the first page is there, the window has its color alone, and never a white one.
      def shown
        page = self.page or return
        @seen = true
        web.hidden = !@surface.hidden?
        find_bar.note.string_value = ""
        @panel.title = page.title
        @panel.toolbar&.validate_visible_items
        @memory["help page"] = page.path
        MacOS.announce(page.title) if @panel.visible?
      end

      def look_for(words, backwards)
        look = Step::WKFindConfiguration.new
        look.backwards = backwards
        look.wraps = true
        web.find_string(words, with_configuration: look) { |found| find_bar.say(found.match_found?) }
      end

      def resize(size)
        return unless size

        web.page_zoom = size
        @memory["help size"] = size
      end

      # The pages are the app's, and take no script.
      def make_web
        look = Step::WKWebViewConfiguration.new
        look.default_webpage_preferences.allows_content_java_script = false
        look.preferences.tab_focuses_links = true
        Step::WKWebView.alloc.init_with_frame(Step::CGRect[0, 0, HelpPanel::SIZE.width, HelpPanel::SIZE.height], configuration: look).tap do |web|
          web.navigation_delegate = self
          web.hidden = true
          web.page_zoom = @memory["help size"] || 1.0
        end
      end

      def make_results
        column = Column.new("page", Named[:help, :pages], HelpPanel::SIZE.width - 40, ->(page) { Drawn.new(page, -> { result(page) }) })
        ThingTable.showing([column], opens: "openFound:", menu: nil) { @found }.tap do |table|
          table.header_view = nil
          table.row_height = 52
          table.accessibility_label = Named[:help, :pages_found]
          table.action = :open_chosen
          table.when_empty { @help.nothing }
        end
      end

      def result(page)
        title = Build.label(page.title)
        title.font = Step::NSFont.bold_system_font_of_size(Step::NSFont.system_font_size)
        Build.fill(Step::NSView.new, Build.column(title, Build.note(page.summary), spacing: 2), margin: 7)
      end

      def make_search
        Step::NSSearchField.new.tap do |field|
          field.delegate = self
          field.placeholder_string = Named[:help, :search_help]
          field.accessibility_label = Named[:help, :search_help]
        end
      end

      def fill
        @search = make_search
        @surface = results.surface
        @surface.hidden = true
        room = Build.fill(Build.fill(Step::NSView.new, web), @surface)
        controller = Step::NSViewController.new
        controller.view = Build.column(find_bar.view, room, spacing: 0)
        [find_bar.view, room].each { |view| view.width_anchor.constraint_equal_to_anchor(controller.view.width_anchor, multiplier: 1.0).active = true }
        controller.view.frame_size = @panel.content_rect_for_frame_rect(@panel.frame).size
        @panel.content_view_controller = controller
        put_toolbar
      end

      def put_toolbar
        bar = Step::NSToolbar.alloc.init_with_identifier("help")
        bar.delegate = self
        bar.display_mode = Step::NSToolbarDisplayModeIconOnly
        @panel.toolbar = bar
        @panel.toolbar_style = Step::NSWindowToolbarStyleUnified
      end

      def way
        Step::NSToolbarItemGroup.alloc.init_with_item_identifier("way").tap do |group|
          group.label = Named[:help, :back_and_forward]
          group.navigational = true
          group.subitems = [button("back", Named[:help, :back], "chevron.backward", "goBack:"), button("forward", Named[:help, :forward], "chevron.forward", "goForward:")]
        end
      end

      def button(name, label, symbol, action)
        Step::NSToolbarItem.alloc.init_with_item_identifier(name).tap do |item|
          item.label = item.tool_tip = label
          item.image = Build.symbol(symbol, label)
          item.target = @panel
          item.action = action
          item.bordered = true
          item.navigational = true
        end
      end
    end

    # What somebody looks for on a page, over the page, as other apps have it.
    class FindBar < Step::NSObject
      adopt :NSSearchFieldDelegate

      attr_reader :view, :field, :note

      # The block looks for words, and backwards if the other argument says so. `done` is called once
      # somebody has found enough.
      def initialize(done, &look)
        super()
        @done = done
        @look = look
        @field = Step::NSSearchField.new
        field.delegate = self
        field.placeholder_string = field.accessibility_label = Named[:help, :find_in_page]
        @note = Build.note("")
        @view = Build.row(field, note, Build.symbol_button("chevron.backward", Named[:help, :find_previous], self, :find_back), Build.symbol_button("chevron.forward", Named[:help, :find_next], self, :find_next), Build.button(Named[:help, :done], self, :hide))
        view.edge_insets = Step::NSEdgeInsets[6, 12, 6, 12]
        view.hidden = true
      end

      def words = field.string_value.to_s
      def show = view.hidden = false

      def hide(_sender)
        view.hidden = true
        note.string_value = ""
        @done.call
      end

      def find(backwards: false) = words.empty? ? note.string_value = "" : @look.call(words, backwards)
      def find_back(_sender) = find(backwards: true)
      def find_next(_sender) = find

      # Says whether the words are there, also to whoever can't see the page.
      def say(found)
        note.string_value = found ? "" : Named[:help, :not_found]
        MacOS.announce(Named[:help, :not_found]) unless found
      end

      def control_text_did_change(_notification) = find

      def control(_field, text_view:, do_command_by_selector:)
        case do_command_by_selector
        when "insertNewline:" then find(backwards: Step::NSEvent.modifier_flags.anybits?(Step::NSEventModifierFlagShift))
        when "cancelOperation:" then hide(nil)
        else return false
        end
        true
      end
    end
  end
end
