# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # A text to print, to share, or to save in a file that somebody asked for: the plan of a
    # day, or the ticket of an order. Whatever goes wrong shows in a sheet on the window.
    class Paper
      # How large the letters of a cake's message are on a page, in points.
      MESSAGE = 22.0

      # `lines` are PrintedLines.
      def initialize(window, name, lines)
        @window = window
        @name = name
        @lines = lines
        @text = lines.map { |line| "#{line.text}\n" }.join
      end

      # The print panel opens over the window.
      def print = Step::NSPrintOperation.print_operation_with_view(page).run_operation_modal_for_window(@window, delegate: nil, did_run_selector: nil, context_info: nil)

      def self.set_up_page(window) = Step::NSPageLayout.page_layout.begin_sheet_using_print_info(Step::NSPrintInfo.shared_print_info, on_window: window) { |_result| }

      def share
        view = @window.content_view
        @picker = Step::NSSharingServicePicker.alloc.init_with_items([@text])
        @picker.show_relative_to_rect(Step::CGRect[view.bounds.size.width / 2, view.bounds.size.height - 60, 1, 1], of_view: view, preferred_edge: Step::NSMinYEdge)
      end

      def export
        panel = Step::NSSavePanel.save_panel
        panel.shows_tag_field = false
        panel.name_field_string_value = "#{@name}.txt"
        panel.begin_sheet_modal_for_window(@window) { |response| write(panel.url&.path) if response == Step::NSModalResponseOK }
      end

      # Saves a PDF, with the panel that macOS has for that.
      def export_pdf
        info = Step::NSPDFInfo.new
        panel = Step::NSPDFPanel.panel
        panel.default_file_name = @name
        panel.begin_sheet_with_pdf_info(info, modal_for_window: @window) { |response| write_pdf(info.url&.path) if response == Step::NSModalResponseOK }
      end

      def write(path) = saving { File.write(path, @text) }

      # AppKit's print code would write the file too, and then wait for macOS to set the file's
      # tags, with nothing in the office answering meanwhile.
      def write_pdf(path)
        page = page()
        saving { File.binwrite(path, "") && page.data_with_pdf_inside_rect(page.bounds).write_to_file(path, atomically: true) }
      end

      private

      def saving
        yield
      rescue SystemCallError => e
        alert = MacOS.alert(Named[:orders, :not_saved, @name], e.message)
        alert.begin_sheet_modal_for_window(@window) { |_response| }
      end

      def page
        Step::NSTextView.alloc.init_with_frame(Step::CGRect[0, 0, 468, 640]).tap do |view|
          @lines.each { |line| view.text_storage&.append_attributed_string(printed(line)) }
        end
      end

      # A message is as it is to be on the cake.
      def printed(line)
        cake = line.cake
        plain = Step::NSMutableAttributedString.alloc.init_with_string(cake ? line.text.delete_suffix(cake.message) : line.text, attributes: PLAIN)
        plain.append_attributed_string(LETTERS.on_icing(cake, MESSAGE)) if cake
        plain.append_attributed_string(Step::NSAttributedString.alloc.init_with_string("\n", attributes: PLAIN))
        plain
      end

      PLAIN = { Step::NSFontAttributeName => Step::NSFont.monospaced_system_font_of_size(12, weight: Step::NSFontWeightRegular) }.freeze
      private_constant :PLAIN
    end
  end
end
