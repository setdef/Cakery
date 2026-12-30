# frozen_string_literal: true

require_relative "../cakes/fill_in_cake"
require_relative "../common/name_list"
require_relative "../common/telling_reasons"
require_relative "../customers/know_customers"
require_relative "../not_kept"
require_relative "../customers/take_contact"

module Bakery
  # Somebody fills in an order, whether it is in the book already or not.
  class FillInOrder < FillInCake
    # `edit` is an EditOrder, or a DraftOrder. `customers` is a KnowCustomers, `allergens` a KnowAllergens, and `photos` the
    # PhotosOnTheWay. `permission` answers `may_change?`, and the others are the repositories.
    def initialize(edit, customers:, allergens:, photos:, permission:, orders:, flavors:, showpieces:)
      super(edit, orders:, flavors:, showpieces:, permission:)
      @customers = customers
      @known_allergens = allergens
      @photos = photos
    end

    def allergens = NameList.allergens(@known_allergens)
    # Whether the customer said that they are allergic to nothing, and noting that.
    def allergy_free? = order.allergy_free == true && order.allergies.empty?
    def say_allergy_free(free) = edit.say_allergy_free(free)

    # Those who ordered before, as KnowCustomers#by_label has them.
    def known = @customers.by_label
    def regulars = known.keys
    def chosen_allergies = order.allergies

    # Notes some parts of who it is for, or of the order itself.
    def change_customer(**parts) = edit.change_customer(**parts)
    def change_order(**parts) = edit.change(**parts)

    # A draft alone: writes it down, which gives the id of the order, and calls the block after each step.
    def write_down
      stop_photo
      edit.write_down
    end
    def watch(&) = edit.watch(&)

    # Those whose name has what the order's says so far.
    def fitting = @customers.fitting(order.customer.name, except: order.customer.id)

    # Adds a picture, by its bytes. Returns why that wasn't possible, as PhotosOnTheWay has it, or nil.
    def add_photo(bytes)
      edit.add_photo(bytes)
      nil
    rescue NotKept => e
      TellingReasons.of(e)
    end

    # Brings a picture that somebody chose, which can take long, and adds it once it is there.
    def bring_photo(source) = @photos.bring(edit, source) { |bytes| keep_photo(bytes) }
    def photo_on_its_way = @photos.coming(edit)
    def stop_photo = @photos.stop(edit)

    # What the bakery takes off, and what a customer who canceled owes, in cents. Neither is less
    # than nothing.
    def set_discount(cents) = edit.change(discount: cents.clamp(0..))
    def set_fee(cents) = edit.change(fee: cents.clamp(0..))

    # Takes a customer who ordered before, by their id.
    def choose_customer(id) = @customers.find(id)&.then { |customer| edit.change(customer:) }

    # Takes a person of the contacts, as a TakeContact does.
    def take_contact(name, numbers) = TakeContact.new(@customers, self, name, numbers)

    # Takes the customer of a label, or somebody else by that name.
    def name_customer(text)
      return if text == order.customer.name

      customer = known[text]
      customer ? edit.change(customer:) : edit.change_customer(name: text)
    end

    private

    # Meanwhile, somebody can have undone taking the order, canceled it, or taken away the right
    # to change the bakery.
    def keep_photo(bytes)
      return unless edit.there?
      return Output::Reason.new(kind: :not_allowed) unless may_change?
      return Output::Reason.new(kind: :canceled) if order.canceled

      add_photo(bytes)
    end
  end
end
