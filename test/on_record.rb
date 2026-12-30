# frozen_string_literal: true

require_relative "../lib/main/core"

# What the Records of a bakery come to, for the tests: a screen asks a use case for each of these.
module OnRecord
  # The order of an id or a number, as it stands, and whether there is one that nobody has canceled.
  def self.order(records, key) = records.orders.find(id(records, key))
  def self.stands?(records, key) = records.orders.all.any? { |order| [order.id, order.number].include?(key) }
  # The id of an order, also by its number.
  def self.id(records, key) = records.orders.there?(key) ? key : records.orders.ids.find { |id| records.orders.find(id).number == key } || raise(KeyError, "no order #{key}")

  def self.flavor(records, name) = records.flavors.all.find { |flavor| flavor.name == name } || raise(KeyError, "nobody bakes #{name} here")
  # The oven with what is in it, and a page of the diary.
  def self.oven(records) = Bakery::Oven.at(records.clock.now, records.settings.oven, records.orders.unfinished)
  def self.diary(records) = Bakery::Diary.new(records.orders.schedule, records.settings.working_day)
  def self.allergens(records) = Bakery::KnowAllergens.new(customers: records.customers, flavors: records.flavors, ingredients: records.ingredients).all
  # The names of the photos that orders have and this device hasn't, since they were added on another one.
  def self.photos_to_come(records) = records.orders.ids.filter_map { |id| records.orders.find(id).photo }.uniq.reject { |name| records.photos[name] }

  # What the book has of a thing, in fields, for a test of what is kept.
  def self.book(records) = records.instance_variable_get(:@book)
  def self.fields(records, kind, id) = book(records).facts[[kind, id]]
end
