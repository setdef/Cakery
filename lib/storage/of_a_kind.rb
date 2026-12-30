# frozen_string_literal: true

module Bakery
  # What every repository has whose things the book has by one kind. It gives the `kind`, and has the `@book` and the UnitOfWork `@work`.
  module OfAKind
    # An id for another one, which no other device gives out.
    def next_id = @work.next_id
    # The ids of those that there are, and of those of the sample, which never leaves the app.
    def ids = @book.ids(kind)
    def samples = @book.samples(kind)
    def sample?(id) = @book.sample?(kind, id)
    # Whether anybody here has ever heard of one, also of one that is gone.
    def heard_of?(id) = @book.heard_of?(kind, id)
    def remove(id) = @work.save(kind, id, { here: nil })
  end
end
