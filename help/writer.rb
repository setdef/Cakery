# frozen_string_literal: true

require "cgi/escape"
require "markly"

module BakeryHelp
  # Writes a page as HTML.
  class Writer < Markly::Renderer::HTML
    def initialize(anchors, **)
      super(**)
      @anchors = anchors
    end

    def header(node)
      block { out("<h", node.header_level, " id=\"", escape_html(@anchors.anchor(node)), "\">", :children, "</h", node.header_level, ">") }
    end

    # A table that is wider than the screen scrolls by itself.
    def table(node)
      @heads = node.first_child.each.map { |cell| Page.words(cell) }
      out("<div class=\"wide\">\n")
      super
      out("</div>\n")
    end

    # Where a row has several, a cell has the heading of its column with it, which style.css shows in
    # front of it once there is no room for columns.
    def table_cell(node)
      return super if @in_header || @column_index.zero? || @heads.size < 3

      out("<td data-head=\"", CGI.escapeHTML(@heads.fetch(@column_index)), "\"", TABLE_CELL_ALIGNMENT.fetch(@alignments[@column_index], ""), ">", :children, "</td>\n")
      @column_index += 1
    end
  end
end
