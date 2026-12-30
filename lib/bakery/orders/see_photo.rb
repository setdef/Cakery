# frozen_string_literal: true

module Bakery
  # Somebody looks at the photo that a customer gave for an order, or waits for another.
  class SeePhoto
    # `edit` is a LookUpOrder, or a DraftOrder, `photos` the PhotosOnTheWay, and `output` answers _PhotoOutput.
    def initialize(edit, photos, output)
      @edit = edit
      @photos = photos
      @output = output
    end

    # Tells `output` of its bytes, or nil, whether another device has yet to share it, what brings another now, or nil, and why the last one
    # didn't come, an Output::Reason, or nil.
    def look = @output.photo(@edit.photo, to_come: @edit.photo_to_come?, coming: @photos.coming(@edit), trouble: @photos.trouble(@edit))
  end
end
