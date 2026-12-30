# frozen_string_literal: true

# What may cross from the bakery to its screens, by the signatures of the view models: texts,
# numbers, times, yes or no, lists and hashes of these, and other view models. A screen that
# names nothing of the bakery (boundaries_test.rb) then has no way to get at an order.
require "minitest/autorun"
require "rbs"

class CrossingTest < Minitest::Test
  # A screen hands in what remembers how to undo something, which gives nothing back, what brings a
  # picture that somebody chose, which it gets back to show how far that is, an error that
  # nobody foresaw, and an invitation or an activity as the system gave it, which
  # has no methods here.
  HANDED_IN = %w[_Activity _History _Invitation _PhotoSource StandardError].freeze
  PLAIN = %w[String Integer Float Numeric Symbol Time Date Array Hash Range].freeze

  # What may not cross in a text of signatures, each with the method that it crosses in.
  # The names of all that may cross, from the signatures of each part that has some.
  CROSSING = { ViewModels: "bakery_view_models", Controllers: "bakery_controllers", Input: "bakery_input" }.flat_map do |part, name|
    File.read(File.expand_path("../sig/#{name}.rbs", __dir__)).scan(/^    (?:class|interface|type) (\w+)/).flatten.map { |one| "#{part}::#{one}" }
  end.freeze

  def self.strangers(text, part = :ViewModels)
    _, _, declarations = RBS::Parser.parse_signature(text)
    models = below(declarations).find { |one| one.name.name == part }
    classes = below(models.members).select { |one| one.respond_to?(:members) }
    # A name for a type crosses when what it stands for may.
    named = below(models.members).grep(RBS::AST::Declarations::TypeAlias)
    known = PLAIN + HANDED_IN + CROSSING + named.map { |one| one.name.to_s } + classes.flat_map { |one| [one.name.to_s, "#{part}::#{one.name}"] }
    held = named.flat_map { |one| strange(one.type, known).map { |type| "#{one.name} has #{type}" } }
    held + classes.flat_map { |one| one.members.flat_map { |member| types(member).flat_map { |type| strange(type, known) }.map { |type| "#{one.name}##{member.name} has #{type}" } } }.uniq
  end

  def self.below(members) = members.grep(RBS::AST::Declarations::Base).flat_map { |one| [one, *(below(one.members) if one.respond_to?(:members))] }

  # The types that a public method takes and gives. No screen makes a view model.
  def self.types(member)
    return [] if member.respond_to?(:visibility) && member.visibility == :private

    case member
    when RBS::AST::Members::MethodDefinition
      return [] if member.name == :initialize || member.singleton?

      member.overloads.flat_map { |one| one.method_type.each_type.to_a }
    when RBS::AST::Members::Attribute then [member.type]
    else []
    end
  end

  def self.strange(type, known)
    below = type.each_type.flat_map { |one| strange(one, known) }
    plain = case type
            when RBS::Types::ClassInstance, RBS::Types::Interface, RBS::Types::Alias then known.include?(type.name.to_s)
            when RBS::Types::Bases::Any, RBS::Types::Bases::Top, RBS::Types::ClassSingleton then false
            else true
            end
    plain ? below : [type.to_s, *below]
  end

  def test_only_plain_values_and_view_models_cross_to_a_screen
    assert_empty CrossingTest.strangers(File.read(File.expand_path("../sig/bakery_view_models.rbs", __dir__)))
  end

  # A presenter that got an order could change it, or ask it what no use case has said.
  def test_only_plain_values_leave_the_use_cases_as_output
    text = File.read(File.expand_path("../sig/bakery_output.rbs", __dir__))

    assert_empty CrossingTest.strangers(text, :Output)
    assert_equal text.scan(/^    class (\w+)/).flatten.sort, text.scan(/^    class (\w+) < Data$/).flatten.sort
    assert_empty output - text.scan(/^    class (\w+)/).flatten
  end

  def test_only_plain_values_go_into_the_use_cases = assert_empty(CrossingTest.strangers(File.read(File.expand_path("../sig/bakery_input.rbs", __dir__)), :Input))

  def output = Dir[File.expand_path("../lib/bakery/*/output.rb", __dir__)].flat_map { |path| File.read(path).scan(/^    class (\w+)/).flatten }

  def test_only_plain_values_and_view_models_cross_from_a_controller
    assert_empty CrossingTest.strangers(File.read(File.expand_path("../sig/bakery_controllers.rbs", __dir__)), :Controllers)
  end

  # A screen gets nothing from elsewhere.
  def test_only_these_and_controllers_cross_from_what_puts_the_bakery_together
    assert_empty CrossingTest.strangers(File.read(File.expand_path("../sig/bakery_main.rbs", __dir__)), :Bakery)
  end

  # The boundaries are the bakery's, so a use case and what it tells or asks never name a presenter, a view model, or the like.
  def test_nothing_in_the_bakery_names_an_adapter
    own = Dir[File.expand_path("../lib/bakery/**/*.rb", __dir__)].flat_map { |path| File.read(path).scan(/^  (?:class|module) (\w+)/).flatten }
    named = %w[bakery bakery_records].map { |name| File.read(File.expand_path("../sig/#{name}.rbs", __dir__)) }.join.scan(/^  (class|module|interface) (\w+)[^\n]*\n(.*?)^  end$/m).filter_map do |kind, name, body|
      name if (kind == "interface" || own.include?(name)) && body.match?(/\b(?:Presenters|ViewModels|Controllers)::/)
    end

    assert_empty named
  end

  def test_a_controller_knows_an_input_boundary_and_no_use_case
    held = held_by_controllers

    refute_empty held
    assert_empty held.transform_values { |types| types.grep_v(/\A(?:_\w+|Numbers)\z/) }.reject { |_, types| types.empty? }
  end

  # The names of the classes and interfaces that each controller holds.
  def held_by_controllers
    _, _, declarations = RBS::Parser.parse_signature(File.read(File.expand_path("../sig/bakery_controllers.rbs", __dir__)))
    CrossingTest.below(declarations).grep(RBS::AST::Declarations::Class).to_h do |one|
      types = one.members.grep(RBS::AST::Members::InstanceVariable).map(&:type)
      [one.name.name.to_s, types.select { |type| type.respond_to?(:name) }.map { |type| type.name.to_s } - PLAIN]
    end
  end

  # Every view model is among the signatures, since Steep says nothing of a class that has none.
  def test_every_view_model_has_a_signature
    text = File.read(File.expand_path("../sig/bakery_view_models.rbs", __dir__))
    made = Dir[File.expand_path("../lib/adapters/*/view_models.rb", __dir__)].flat_map { |path| File.read(path).scan(/^    class (\w+)/).flatten }

    assert_empty made - text.scan(/^    class (\w+)/).flatten
  end

  # The ways in which somebody in a hurry hands a screen more than it may have.
  HURRIED = {
    "def order: () -> Order" => "Order", "def orders: () -> Array[Order]" => "Order", "def order: () -> untyped" => "untyped", "def edit: () -> EditOrder?" => "EditOrder", "attr_reader records: _Records" => "_Records",
    "def each: () { (Cake) -> void } -> void" => "Cake", "def facts: () -> Hash[String, untyped]" => "untyped", "def book: () -> _Journal" => "_Journal", "def on: ({ order: Order }) -> void" => "Order", "def reader: () -> ^() -> Order" => "Order"
  }.freeze

  def test_whoever_hands_a_screen_more_is_told_of_it
    HURRIED.each do |member, type|
      told = CrossingTest.strangers("module Bakery\n  module ViewModels\n    class Hurried\n      @order: Order\n      #{member}\n    end\n  end\nend\n")

      assert(told.any? { |words| words.match?(/\AHurried#\w+ has #{type}\z/) }, "#{member} got through: #{told}")
    end
    assert_empty CrossingTest.strangers("module Bakery\n  module ViewModels\n    class Careful\n      @order: Order\n      def initialize: (Order order) -> void\n      private def order: () -> Order\n    end\n  end\nend\n")
  end
end
