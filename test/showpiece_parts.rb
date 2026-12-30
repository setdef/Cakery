# frozen_string_literal: true

require_relative "../lib/main/core"

# Puts together what the tests need of the cakes that the bakery shows, as Main does it.
module ShowpieceParts
  # What somebody fills in of one, a new one or that of an id.
  def self.draft(records, id = nil, history:)
    Bakery::DraftShowpiece.new(id, showpieces: records.showpieces, flavors: records.flavors, prices: records.settings, clock: records.clock, acts: records.acts(history))
  end

  # Shows a cake by a name, and gives its id.
  def self.show(records, cake, name:, history:)
    showpieces = records.showpieces
    showpieces.next_id.tap { |id| records.acts(history).act("New Showpiece") { showpieces.save(Bakery::Idea.new(id:, name:, cake:)) } }
  end
end
