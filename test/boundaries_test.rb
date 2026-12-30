# frozen_string_literal: true

# Which box of Figure 22.2 in _Clean Architecture_ may point at which, as DESIGN.md has it. It reads the source and runs
# none of it, so it checks the iPhone's screens on any computer.
require "archunit"
require "minitest/autorun"
require "fileutils"
require "tmpdir"

class BoundariesTest < Minitest::Test
  ROOT = File.expand_path("..", __dir__)
  # Each box of the figure, and the files that are in it.
  BOXES = {
    "entities" => %r{\Alib/bakery/\w+\.rb\z}, "input" => %r{\Alib/bakery/\w+/input\.rb\z}, "output" => %r{\Alib/bakery/\w+/output\.rb\z}, "boundaries" => %r{\Alib/bakery/\w+/boundary\.rb\z}, "interactors" => %r{\Alib/bakery/\w+/(?!(?:input|output|boundary)\.rb)\w+\.rb\z},
    "controllers" => %r{\Alib/adapters/\w+/controller\.rb\z}, "presenters" => %r{\Alib/adapters/(?:formats/|words\.rb|\w+/(?:\w+_)?presenter\.rb\z)}, "view_models" => %r{\Alib/adapters/\w+/view_models\.rb\z}, "typing" => %r{\Alib/adapters/typing/},
    "storage" => %r{\Alib/storage/(?!icloud/)}, "icloud" => %r{\Alib/storage/icloud/}, "devices" => %r{\Alib/devices/},
    "apple" => %r{\Alib/screens/apple/}, "macos" => %r{\Alib/screens/macos/}, "ios" => %r{\Alib/screens/ios/}, "configurations" => %r{\Alib/main/(?:sample|trial)\.rb\z}
  }.freeze
  # Puts the others together, and so may use every one of them. None may use it.
  MAIN = %r{\Alib/main/}
  # The arrows of the figure: what each box may point at. What it has for interfaces are in the
  # signatures, where crossing_test.rb looks, and `boundaries` have what Ruby needs of one beside, such as the errors. A screen also reads what somebody types, and has files of its
  # app's in common with another screen, or in another program's form, for which the figure has no box.
  MAY_USE = {
    "entities" => [], "input" => [], "output" => [], "boundaries" => %w[entities], "interactors" => %w[entities input output boundaries],
    "controllers" => %w[input typing], "presenters" => %w[output view_models typing], "view_models" => [], "typing" => [],
    "storage" => %w[entities boundaries], "icloud" => %w[entities boundaries storage devices], "devices" => %w[entities boundaries],
    "apple" => [], "macos" => %w[view_models apple typing], "ios" => %w[view_models apple typing]
  }.freeze
  # Messages that no part may send, since they are how its work comes back to where it was. A
  # view model puts into words what a use case found out, and looks for nothing itself. A
  # screen gets nothing out of an object but what the object answers.
  LEAVES = {
    "view_models" => %i[select filter filter_map keep_if reject delete_if find detect find_index sort sort_by min max minmax min_by max_by sum group_by partition reduce inject count any? all? none? tally positive? negative? > < >= <= <=>],
    "controllers" => %i[select filter filter_map keep_if reject delete_if find detect find_index sort sort_by min max minmax min_by max_by sum group_by partition reduce inject count any? all? none? tally positive? negative? > < >= <= <=>],
    "macos" => %i[instance_variable_get instance_variables instance_eval instance_exec send __send__ const_get], "ios" => %i[instance_variable_get instance_variables instance_eval instance_exec send __send__ const_get]
  }.freeze
  # Without this, only what a file requires counts, and not the constants that it uses.
  EVERYTHING = ArchUnit::CheckOptions.new(dependency_analysis: :imports_and_constants)

  # Where a file below a root points at a box that it may not: the file, that box, and in words what it
  # reached for.
  def self.reaches(root)
    rule = MAY_USE.reduce(layers(root, BOXES)) { |all, (box, others)| all.where_layer(box).may_only_depend_on_layers(*others) }
    arrows(rule.check(EVERYTHING))
  end

  # Where a file requires one of Main's. Main has the same modules as the screens, so the names of these say
  # nothing.
  def self.leans_on_main(root)
    rest = %r{\Alib/(?!main/)}
    arrows(layers(root, { "main" => MAIN, "rest" => rest }).where_layer("rest").may_not_depend_on_layers("main").check)
  end

  def self.layers(root, boxes) = boxes.reduce(ArchUnit.project_layers(root)) { |rule, (box, files)| rule.layer(box).defined_by(files) }

  def self.arrows(violations)
    violations.flat_map do |violation|
      next [["", "", "a box has no files: #{violation.inspect}"]] unless violation.respond_to?(:dependency)

      violation.dependency.cumulated_edges.map { |edge| [edge.source, violation.target_layer, reached(edge)] }
    end
  end

  def self.reached(edge)
    names = edge.evidence.map { |one| "#{one.name} in line #{one.line_number}" }.uniq
    "#{edge.source} may not reach #{edge.target}: #{names.empty? ? 'it requires that' : names.join(', ')}"
  end

  # Where a file sends a message that its part leaves to another, as above.
  def self.sends(root)
    LEAVES.flat_map do |part, names|
      ArchUnit.project_files(root).in_path(BOXES.fetch(part)).should_not.contain_calls_named(names).check(EVERYTHING).map do |violation|
        call = violation.call
        [call.file, "#{call.file} may not send #{call.name} in line #{call.line}"]
      end
    end
  end

  def test_every_arrow_is_one_of_the_figure_s = assert_empty(BoundariesTest.reaches(ROOT).map(&:last))
  def test_nothing_leans_on_main = assert_empty(BoundariesTest.leans_on_main(ROOT).map(&:last))
  def test_no_part_sends_what_it_leaves_to_another = assert_empty(BoundariesTest.sends(ROOT).map(&:last))

  def test_every_file_is_in_one_box
    Dir[File.join(ROOT, "lib/**/*.rb")].map { |path| path.delete_prefix("#{ROOT}/") }.each do |file|
      boxes = BOXES.count { |_, files| file.match?(files) }

      assert(file.match?(MAIN) ? boxes < 2 : boxes == 1, "#{file} is in #{boxes} boxes")
    end
  end

  # Each box, with a file in it of somebody in a hurry, and what they name there.
  CROSSED = {
    "lib/bakery/hurried.rb" => %w[EditOrder Journal Forms Words], "lib/bakery/orders/hurried.rb" => %w[Folder Forms UndoHistory ViewModels::Nothing Words], "lib/bakery/pantry/input.rb" => %w[Order Words], "lib/bakery/search/output.rb" => %w[Order Words],
    "lib/adapters/hurried/controller.rb" => %w[Order EditOrder Words ViewModels::Nothing], "lib/adapters/hurried/view_models.rb" => %w[Order Records EditOrder Words Folder UndoHistory], "lib/adapters/hurried/presenter.rb" => %w[Order Records EditOrder Painter], "lib/adapters/typing/hurried.rb" => %w[Order Words],
    "lib/storage/hurried.rb" => %w[EditOrder Words], "lib/devices/hurried.rb" => %w[EditOrder Trial], "lib/screens/apple/hurried.rb" => %w[EditOrder Trial],
    "lib/screens/macos/hurried.rb" => %w[Order EditOrder Folder Words Sample], "lib/screens/ios/hurried.rb" => %w[Order EditOrder Folder Words Sample]
  }.freeze

  def test_whoever_crosses_a_boundary_is_told_what_they_reached_for
    in_a_hurry(CROSSED.transform_values { |names| "[#{names.join(', ')}]" }) do |root|
      told = BoundariesTest.reaches(root).map(&:last)

      CROSSED.each { |file, names| names.each { |name| assert(told.any? { |words| words.match?(/\A#{Regexp.escape(file)} may not reach .*\b#{name} in line 3/) }, "#{file} got at #{name}") } }
    end
  end

  def test_whoever_leans_on_main_is_told_of_it
    in_a_hurry({ "lib/screens/macos/hurried.rb" => "nil" }) do |root|
      File.write(File.join(root, "lib/screens/macos/hurried.rb"), "require_relative \"../../main/trial\"\n")

      assert_equal ["lib/screens/macos/hurried.rb"], BoundariesTest.leans_on_main(root).map(&:first)
    end
  end

  # The ways round an object that a hurried contributor tries, and a view model that searches.
  def test_whoever_goes_round_an_object_is_told_of_it
    tried = { "lib/screens/macos/hurried.rb" => "[@shelf.instance_variable_get(:@shelf), @shelf.send(:shelf), @shelf.instance_eval { @shelf }]", "lib/adapters/hurried/view_models.rb" => "@stock.shelves.select(&:low).sort_by(&:level)" }
    in_a_hurry(tried) do |root|
      told = BoundariesTest.sends(root).filter_map { |file, words| [file[/macos|view_models/], words[/send (\w+)/, 1]] if tried.key?(file) }

      assert_equal [%w[macos instance_eval], %w[macos instance_variable_get], %w[macos send], %w[view_models select], %w[view_models sort_by]], told.sort
    end
  end

  # An error gives a reason, and a presenter says it. One that nobody wrote a sentence for would show only as something else goes wrong.
  def test_every_reason_that_the_bakery_gives_has_its_words
    said = File.read(File.join(ROOT, "lib/adapters/common/reasons_presenter.rb"))
    given = files("lib/{bakery,storage,screens/apple}/**/*.rb").flat_map do |file|
      File.read(File.join(ROOT, file)).scan(/raise\(?\s?(?:NotKept|CannotOpen|InUse|NotAge)(?:\.new\(|, )[^:\n]*:(\w+)(?: : :(\w+))?|super\(:(\w+)|initialize\(reason = :(\w+)|Reason\.new\(kind: :(\w+)|arrived\.call\(nil, :(\w+)\)/).flatten.compact
    end

    assert_operator given.uniq.size, :>, 15
    assert_empty given.uniq.reject { |reason| said.include?(":#{reason}") || said.include?("#{reason}: ") }
  end

  # What is raised with nobody to take it fails only a test that listens for it.
  def test_every_test_of_step_or_of_a_part_that_may_use_it_listens_for_what_nobody_takes
    loads = files("test/*_test.rb").select { |file| File.read(File.join(ROOT, file)).match?(%r{^require(_relative)? "(step"|\.\./lib/(devices/|screens/(apple|macos)/|storage/icloud/|main/macos"))}) }

    refute_empty loads
    assert_empty loads.reject { |file| File.read(File.join(ROOT, file)).include?(%(require_relative "nothing_unheard")) }
  end

  private

  # Gives the block a copy of the app in which somebody added files, each with a method that comes to such code.
  def in_a_hurry(files)
    Dir.mktmpdir do |place|
      FileUtils.cp_r([File.join(ROOT, "Gemfile"), File.join(ROOT, "lib")], place)
      FileUtils.mkdir_p(File.join(place, "lib/adapters/hurried"))
      files.each { |file, code| File.write(File.join(place, file), "module Bakery\n  class Hurried\n    def look = #{code}\n  end\nend\n") }
      yield File.realpath(place)
    end
  end

  def files(pattern) = Dir[File.join(ROOT, pattern)].map { |path| path.delete_prefix("#{ROOT}/") }.sort
end
