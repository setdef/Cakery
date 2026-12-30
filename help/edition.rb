# frozen_string_literal: true

require "cgi/escape"
require "json"
require_relative "volume"

module BakeryHelp
  # Makes of a Volume the files that an app shows, by their paths below lib/screens/help/.
  class Edition
    STYLE = File.read(File.join(__dir__, "style.css"), encoding: "UTF-8")

    # `files` has what is in each file of the suite, by its path there.
    def initialize(volume, files)
      @volume = volume
      @files = files
    end

    def files = shown.transform_keys { |path| "#{folder}/#{path}" }.merge("#{folder}/pages.json" => list)

    private

    def shown = { "style.css" => STYLE, **pages, **@files.slice(*@volume.pictures) }

    # What the app finds a page by, for its search and for a screen that leads to one.
    def list = "#{JSON.pretty_generate(@volume.pages.map { |path, page| { path: Page.made(path), title: page.title, summary: page.summary, headings: page.headings, text: page.text } })}\n"
    # Where the app has what is for the device.
    def folder = @volume.device.folder
    def pages = @volume.pages.to_h { |path, page| [Page.made(path), sheet(page)] }

    def sheet(page)
      up = "../" * page.path.count("/")
      <<~HTML
        <!DOCTYPE html>
        <html lang="en">
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <title>#{CGI.escapeHTML(page.title)}</title>
        <meta name="description" content="#{CGI.escapeHTML(page.summary)}">
        <link rel="stylesheet" href="#{up}style.css">
        </head>
        <body class="#{folder}">
        <main>
        #{page.html.chomp}
        </main>
        </body>
        </html>
      HTML
    end
  end
end
