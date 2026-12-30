# frozen_string_literal: true

module BakeryHelp
  # What a link calls each heading of a page, as GitHub does, so that one link works in both places.
  class Headings
    def initialize(root)
      @anchors = {}
      taken = Hash.new(-1)
      root.walk do |node|
        next unless node.type == :header

        name = Headings.name(node.to_plaintext.strip)
        @anchors[line(node)] = (again = taken[name] += 1).zero? ? name : "#{name}-#{again}"
      end
    end

    # A heading has the name that it began with, also once it has lost what it says of a device.
    def anchor(node) = @anchors.fetch(line(node))

    def self.name(words) = words.downcase.gsub(/[^\p{L}\p{M}\p{N}\p{Pc}\- ]/, "").tr(" ", "-")

    private

    def line(node) = node.source_position[:start_line]
  end
end
