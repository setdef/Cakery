# frozen_string_literal: true

# Holds what the view models and the controllers take and give to their signatures, while tests use them. What
# comes from the bakery is often `untyped`, which Steep takes for anything.
require "logger"
require "rbs"
require "rbs/test"

module HeldToSignatures
  SIGNATURES = %w[bakery bakery_records bakery_input bakery_output bakery_controllers bakery_main bakery_view_models].map { |name| Pathname(File.expand_path("../sig/#{name}.rbs", __dir__)) }.freeze

  # Raises an RBS::Test::Tester::TypeError as something else crosses, from now on.
  def self.watch(models) = hold(models.constants.map { |name| models.const_get(name) })

  # The same for some classes.
  def self.hold(classes)
    RBS.logger_level = Logger::ERROR
    loader = RBS::EnvironmentLoader.new
    loader.add(library: "date", version: nil)
    SIGNATURES.each { |path| loader.add(path:) }
    tester = RBS::Test::Tester.new(env: RBS::Environment.from_loader(loader).resolve_type_names)
    classes.each { |model| tester.install!(model, sample_size: nil, unchecked_classes: []) }
  end
end
