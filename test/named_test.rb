# frozen_string_literal: true

# What stands on the buttons, the fields, and the titles of both apps. It reads the source of the screens, and runs none of it.
require "minitest/autorun"
require_relative "../lib/adapters/common/mac_names_presenter"
require_relative "../lib/adapters/common/phone_names_presenter"

class NamedTest < Minitest::Test
  ROOT = File.expand_path("../lib/screens", __dir__)
  APPS = { "macos" => Bakery::Presenters::MacNamesPresenter::NAMES, "ios" => Bakery::Presenters::PhoneNamesPresenter::NAMES }.freeze

  # Texts that no screen shows: what a Mac or an iPhone remembers something by, or a file is called. A file of `pieces` is about Apple's
  # names, for Rubyists.
  KEPT = ["Cake Inches", "Cakery", "Locked Copy", "Copy", "NSWindow Frame"].freeze
  READABLE = /\A[A-Z][a-z]+(?: |…|\z|’|,|\.|:)|\A[A-Z] [A-Za-z]+/

  def sources(app) = Dir[File.join(ROOT, app, "*.rb")].reject { |file| file.end_with?("/pieces.rb") }.to_h { |file| [File.basename(file), File.readlines(file).reject { |line| line.lstrip.start_with?("#") }] }

  def test_each_name_that_a_screen_asks_for_is_there_and_no_other
    APPS.each do |app, names|
      code = sources(app).values.join
      asked = code.scan(/Named\[:(\w+), :(\w+)/).map { |part, name| [part.to_sym, name.to_sym] }
      words = code.scan(/\w+/).uniq

      assert_empty(asked.uniq.reject { |part, name| names.fetch(part, {}).key?(name) }, app)
      # Some are asked for by a name that the screen works out, such as that of a style of letters.
      assert_empty(names.flat_map { |part, some| some.keys.grep(Symbol).reject { |name| asked.include?([part, name]) || words.include?(name.to_s) } }, app)
    end
  end

  # A room of the office goes by its name, which is that of a part of the book of orders too, and what a Mac remembers.
  def test_no_screen_types_a_word_of_its_own
    APPS.each do |app, names|
      rooms = names.fetch(:rooms, { "All Orders" => nil, "Cakes" => nil }).keys.grep(String)
      typed = sources(app).flat_map do |file, lines|
        lines.reject { |line| line.match?(/raise|require|Step\.framework|ENV/) }.flat_map { |line| line.scan(/"((?:[^"\\#]|\\.)*)"/).flatten }.grep(READABLE).reject { |text| KEPT.any? { |kept| text.start_with?(kept) } || rooms.include?(text) }.map { |text| "#{file}: #{text}" }
      end

      assert_empty typed, app
    end
  end
end
