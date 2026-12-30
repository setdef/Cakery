# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

# What a Mac can tell of the iPhone's screens: only an app has UIKit, so this
# compares what they use with the headers of UIKit that the macOS SDK has.
require "date"
require "json"
require "fileutils"
require "tmpdir"
require "minitest/autorun"
require "prism"
require "step"
require "step/macos/toolchain"
require "step/ios/facts_file"
require_relative "nothing_unheard"

class IPhoneNamesTest < Minitest::Test
  FOLDER = File.expand_path("../lib", __dir__)
  FILES = Dir[File.join(FOLDER, "{screens/ios,screens/apple,devices,storage/icloud}", "**", "*.rb")] + [File.join(FOLDER, "main/ios.rb")]
  SDK = Step::Toolchain.sdk
  # What a protocol lets a class leave out isn't in the tables, nor is what UIKit adds to every object
  # for VoiceOver.
  OPTIONAL = Dir[File.join(SDK, "System/iOSSupport/System/Library/Frameworks/UIKit.framework/Headers", "{*Traits,UIAccessibility}.h")].flat_map { |path| File.read(path).scan(/^@property\b[^;]*?(\w+)\s*(?:API_\w+.*)?;/).flatten }
  # What a String, a Time, or another object of Ruby's answers.
  RUBY = [Object, Module, Class, Kernel, Comparable, String, Symbol, Integer, Float, Array, Hash, Range, Proc, Time, Date, Set, Data, Struct, Enumerator, FileUtils, Exception, Regexp.singleton_class, JSON.singleton_class, Dir.singleton_class, File.singleton_class, FFI::Pointer].freeze

  FACTS = Step::FactsFile.new(Step::AppSource.new(FILES), sdk: SDK)
  # What `step-facts` finds the app's names in, so that a name in here is in the app.
  TABLES = FACTS.tables
  OWNERS = TABLES["classes"].merge(TABLES["protocols"])
  NODES = FILES.flat_map { |path| [Prism.parse_file(path).value].tap { |nodes| nodes.each { |node| nodes.concat(node.compact_child_nodes) } }.map { |node| [path, node] } }

  def says(path, node, what) = "#{File.basename(path)}:#{node.location.start_line}: #{what}"

  # What `C::Name` or `Step::Name` gives.
  def apple_s(node)
    node.name.to_s if node.is_a?(Prism::ConstantPathNode) && %w[C Step].include?(node.parent&.slice)
  end

  # The names of the Ruby methods that send a selector, without its keywords.
  def spellings(selector)
    name, = Step::Names.ruby(selector)
    return [] unless name

    setter = name.delete_prefix("set_")
    [name, "#{setter}=", setter.sub(/\Ais_/, "").then { |one| "#{one}?" }]
  end

  def selectors_of(owner, level)
    entry = OWNERS[owner] or return []
    entry.fetch(level, {}).keys + [entry["super"], *entry["protocols"]].compact.flat_map { |above| selectors_of(above, level) }
  end

  def test_every_class_and_constant_is_one_of_apple_s
    # A constant of Ruby's starts with a capital letter. One of C's often starts with a small k, and
    # the tag of a struct with an underscore.
    known = %w[classes protocols structs enums variables statics].flat_map { |kind| TABLES[kind].keys }.to_set { |name| name.sub(/\A_+/, "").sub(/\Ak(?=[A-Z])/, "K") } + %w[Error Pointer Struct WeakRef]
    unknown = NODES.filter_map { |path, node| apple_s(node)&.then { |name| says(path, node, name) unless known.include?(name) } }

    assert_empty unknown.uniq
  end

  # Which class an object has isn't in the source, so any class's method will do.
  def test_every_message_is_one_that_something_answers
    known = OWNERS.values.flat_map { |owner| owner.values_at("instance", "class").compact.flat_map(&:keys) }.uniq.flat_map { |selector| spellings(selector) }.to_set
    known.merge(OPTIONAL.flat_map { |name| [Step::Names.snake(name), "#{Step::Names.snake(name)}="] })
    known.merge(TABLES["functions"].keys.map { |name| Step::Names.snake(name) })
    TABLES["structs"].each_value { |struct| known.merge(struct["fields"].flat_map { |field| [Step::Names.snake(field), "#{Step::Names.snake(field)}="] }) }
    known.merge(RUBY.flat_map { |owner| owner.instance_methods + owner.private_instance_methods + owner.methods }.map(&:to_s))
    known.merge([Step, Step::Object].flat_map(&:methods).map(&:to_s) + Step::WeakRef.instance_methods.map(&:to_s))
    known.merge(defined_in_the_bakery)
    unknown = NODES.filter_map { |path, node| says(path, node, node.name) if node.is_a?(Prism::CallNode) && !known.include?(node.name.to_s) }

    assert_empty unknown.uniq
  end

  # A message to a class says which class, so it has to be a method of that one.
  def test_every_message_to_a_class_is_one_of_its_methods
    unknown = NODES.filter_map do |path, node|
      next unless node.is_a?(Prism::CallNode) && node.receiver && (owner = apple_s(node.receiver)) && TABLES["classes"].key?(owner)
      next if %i[new alloc].include?(node.name)

      says(path, node, "#{owner}.#{node.name}") unless selectors_of(owner, "class").flat_map { |selector| spellings(selector) }.include?(node.name.to_s)
    end

    assert_empty unknown.uniq
  end

  # Those of the lists that came after the first SDK that the app can be made with, by the version that brought them. An SDK from
  # before doesn't have them.
  CAME = { "UIArrangementViewController" => "27.1" }.transform_values { |version| Gem::Version.new(version) }.freeze

  # The lists say it of the SDK that this runs with, so a later one can add to them.
  def test_every_view_of_uikit_is_in_the_app_or_left_out_with_a_reason
    lists = Module.new { module_eval(File.read(File.join(FOLDER, "screens/ios/pieces.rb"))) }::Bakery::IOS
    headers = Dir[File.join(SDK, "System/iOSSupport/System/Library/Frameworks/UIKit.framework/Headers", "*.h")]
    above = headers.flat_map { |path| File.read(path, encoding: "UTF-8").scan(/^[^@\n]*@interface\s+(\w+)\s*(?:<[^>]*>)?\s*:\s*(\w+)/) }.to_h
    views = above.keys.select { |name| ancestry(name, above).intersect?(%w[UIView UIViewController]) }

    sdk = Gem::Version.new(JSON.parse(File.read(File.join(SDK, "SDKSettings.json"))).fetch("Version"))
    listed = (lists::PIECES.keys + lists::LEFT_OUT.keys).reject { |name| CAME.fetch(name, sdk) > sdk }

    assert_equal [[], []], [views - listed, listed - views]
    lists::PIECES.each_value { |_, file| assert(FILES.any? { |path| File.basename(path) == file }, file) }
  end

  # Whoever packages the app can't know that a name which step-facts can't tell is no lack of the app's.
  def test_step_facts_can_tell_every_name_of_the_app
    parts = %w[bakery adapters storage devices screens/apple screens/ios].flat_map { |part| Dir[File.join(FOLDER, part, "**", "*.rb")] }
    given = [File.expand_path("../main.rb", __dir__), *%w[core sample trial ios].map { |name| File.join(FOLDER, "main/#{name}.rb") }, *parts]

    assert_empty Step::AppSource.new(given).unknown
  end

  private

  def ancestry(name, above) = above.key?(name) ? [above[name], *ancestry(above[name], above)] : []

  def defined_in_the_bakery
    Dir[File.join(FOLDER, "**", "*.rb")].flat_map do |path|
      nodes = [Prism.parse_file(path).value]
      nodes.each { |node| nodes.concat(node.compact_child_nodes) }
      nodes.flat_map { |node| defined_by(node) }
    end
  end

  # The names of a `def`, and those that `attr_accessor`, its like, `Data.define`, and `Struct.new` are given.
  def defined_by(node)
    return [node.name.to_s] if node.is_a?(Prism::DefNode)
    return [] unless node.is_a?(Prism::CallNode) && (%i[attr_reader attr_writer attr_accessor define].include?(node.name) || (node.name == :new && node.receiver&.slice == "Struct"))

    node.arguments.arguments.grep(Prism::SymbolNode).flat_map { |name| [name.unescaped, "#{name.unescaped}="] }
  end
end
