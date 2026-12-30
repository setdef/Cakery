# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "kit"

Step.framework("WebKit")

module Bakery
  module IOS
    # The pages of the help that somebody has gone through, from the contents on. It is kept while the
    # help is closed, so that they find it where they left it.
    class HelpPages < C::UINavigationController
      attr_accessor :help

      # `help` is as a Helping has it, a controller and its view model. The block is called when somebody closes the help.
      def self.for(help, &close)
        controller, shown = help
        controller.look
        controller.look_at
        contents = HelpPage.for(help, shown.page, close)
        contents.searches = true
        alloc.init_with_root_view_controller(contents).tap { |pages| pages.help = help }
      end

      # Shows a HelpPage of the view models, and the part of it that a link leads to, if any.
      def show(page, part = nil, animated: true)
        top = top_view_controller
        return if top.page.path == page.path && part.nil?

        push_view_controller(HelpPage.for(help, page, top.close, part), animated:)
      end
    end

    # One page of the help. A link in it leads to a page of its own, so the way back is the one that every
    # other screen has.
    class HelpPage < C::UIViewController
      adopt :WKNavigationDelegate, :UISearchResultsUpdating

      attr_accessor :help, :page, :part, :close, :searches

      def self.for(help, page, close, part = nil)
        new.tap do |screen|
          screen.help = help
          screen.page = page
          screen.close = close
          screen.part = part
          screen.title = page.title
        end
      end

      def view_did_load
        super
        view.background_color = C::UIColor.system_background_color
        # The page has its title already. The button of the page after this one has it too.
        navigation_item.title_view = C::UIView.new
        navigation_item.right_bar_button_item = Kit.bar_button(Named[:help, :close_help], "xmark", &HelpPage.closing(close))
        add_search if searches
        @web = Kit.fill(view, HelpPage.web_view(self))
        open_page
      end

      # Made here, since UIKit keeps the block of a button, which would hold the screen.
      def self.closing(close) = ->(_action) { close.call }

      # The pages are the app's, and take no script.
      def self.web_view(delegate)
        look = C::WKWebViewConfiguration.new
        look.default_webpage_preferences.allows_content_java_script = false
        C::WKWebView.alloc.init_with_frame(C::CGRect[0.0, 0.0, 0.0, 0.0], configuration: look).tap do |web|
          web.navigation_delegate = delegate
          web.allows_link_preview = false
          # Otherwise it is white until the page is there, also at night.
          web.opaque = false
          web.background_color = C::UIColor.system_background_color
        end
      end

      # The other methods of the protocol start with webView: too, so in Ruby they are one.
      def web_view(_web, decide_policy_for_navigation_action:, decision_handler:)
        action = decide_policy_for_navigation_action
        follows = action.navigation_type == C::WKNavigationTypeLinkActivated
        follow(action.request.url) if follows
        decision_handler.call(follows ? C::WKNavigationActionPolicyCancel : C::WKNavigationActionPolicyAllow)
      end

      # iOS can end what shows the page while the app is out of sight, and leaves it empty.
      def web_view_web_content_process_did_terminate(_web) = open_page

      # The words change under the search as somebody types them.
      def update_search_results_for_search_controller(search) = search.search_results_controller.look_up(search.search_bar.text.to_s)

      private

      def open_page
        folder = C::NSURL.file_url_with_path(help.last.folder, is_directory: true)
        url = C::NSURL.url_with_string([page.path, part].compact.join("#"), relative_to_url: folder)
        @web.load_file_url(url, allowing_read_access_to_url: folder)
      end

      def follow(url)
        return C::UIApplication.shared_application.open_url(url, options: {}, completion_handler: nil) unless url.file_url?

        path = url.path.to_s.rpartition("/#{File.basename(help.last.folder)}/").last
        controller, shown = help
        controller.find(path)
        shown.page&.then { |page| navigation_controller.show(page, url.fragment&.to_s) }
      end

      def add_search
        results = HelpResults.for(help, C::WeakRef.new(self))
        search = C::UISearchController.alloc.init_with_search_results_controller(results)
        search.search_results_updater = self
        search.search_bar.placeholder = Named[:help, :search_help]
        navigation_item.search_controller = search
        navigation_item.hides_search_bar_when_scrolling = false
        self.defines_presentation_context = true
      end
    end

    # The pages that have the words somebody looks for.
    class HelpResults < C::UITableViewController
      attr_accessor :help, :rows

      # `contents` is a weak reference to the page that has the search.
      def self.for(help, contents)
        alloc.init_with_style(C::UITableViewStylePlain).tap do |results|
          results.help = help
          results.rows = HelpRows.new(contents)
        end
      end

      def view_did_load
        super
        table_view.data_source = table_view.delegate = rows
      end

      def look_up(words)
        controller, shown = help
        controller.look_up(words)
        rows.found = shown.pages
        nothing = shown.nothing unless words.strip.empty?
        table_view.background_view = nothing ? Kit.scrolling(Kit.unavailable(nothing, symbol: "magnifyingglass")) : nil
        table_view.separator_style = nothing ? C::UITableViewCellSeparatorStyleNone : C::UITableViewCellSeparatorStyleSingleLine
        table_view.reload_data
      end
    end

    class HelpRows < C::NSObject
      adopt :UITableViewDataSource, :UITableViewDelegate

      attr_accessor :found

      def initialize(contents)
        super()
        @contents = contents
        @found = []
      end

      # The other methods of both protocols start with tableView:, so in Ruby they are one.
      def table_view(table, number_of_rows_in_section: nil, cell_for_row_at_index_path: nil, did_select_row_at_index_path: nil)
        return found.size if number_of_rows_in_section
        return cell(found[cell_for_row_at_index_path.row]) if cell_for_row_at_index_path

        table.deselect_row_at_index_path(did_select_row_at_index_path, animated: true)
        @contents.navigation_controller.show(found[did_select_row_at_index_path.row])
      end

      private

      def cell(page)
        content = C::UIListContentConfiguration.subtitle_cell_configuration
        content.text = page.title
        content.secondary_text = page.summary
        content.secondary_text_properties.color = C::UIColor.secondary_label_color
        content.secondary_text_properties.number_of_lines = 2
        C::UITableViewCell.alloc.init_with_style(C::UITableViewCellStyleDefault, reuse_identifier: nil).tap do |cell|
          cell.content_configuration = content
          cell.accessory_type = C::UITableViewCellAccessoryDisclosureIndicator
        end
      end
    end
  end
end
