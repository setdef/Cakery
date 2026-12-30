# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "step"

Step.framework("ImageIO")

module Bakery
  # A picture as an order keeps it: a JPEG that is upright, at most LONGEST pixels wide and
  # high, and has none of what else was in the file, such as the place where it was taken.
  # ImageIO reads each format that it knows, without the whole of a large one in memory.
  module KeptPicture
    LONGEST = 1600
    QUALITY = 0.8

    # The bytes of it, or nil when the file at an NSURL has no picture that ImageIO can read.
    def self.of(url)
      none = {} #: Hash[untyped, untyped]
      source = Step.cg_image_source_create_with_url(url, none) or return
      options = { Step::KCGImageSourceCreateThumbnailFromImageAlways => true, Step::KCGImageSourceCreateThumbnailWithTransform => true, Step::KCGImageSourceThumbnailMaxPixelSize => LONGEST }
      picture = Step.cg_image_source_create_thumbnail_at_index(source, Step.cg_image_source_get_primary_image_index(source), options)
      picture && jpeg(picture)
    end

    def self.jpeg(picture)
      data = Step::NSMutableData.data
      none = {} #: Hash[untyped, untyped]
      file = Step.cg_image_destination_create_with_data(data, "public.jpeg", 1, none)
      Step.cg_image_destination_add_image(file, picture, { Step::KCGImageDestinationLossyCompressionQuality => QUALITY })
      data.bytes.read_bytes(data.length) if Step.cg_image_destination_finalize(file)
    end
  end

  # A picture that somebody chose, on its way to an order, wherever it comes from. An
  # NSItemProvider gives it, which first gets it from iCloud where it has to.
  class ChosenPicture
    TYPE = "public.image"

    # How far it is, as an NSProgress, once `bring` was sent.
    attr_reader :progress

    # One in a file, which can be gone.
    def self.file(path) = new((Step::NSItemProvider.alloc.init_with_contents_of_url(Step::NSURL.file_url_with_path(path)) if File.file?(path)))
    # One that the app has in memory, as a camera gives it. The block gives it as a JPEG.
    def self.encoded(&jpeg)
      new(Step::NSItemProvider.new.tap do |provider|
        provider.register_data_representation_for_type_identifier("public.jpeg", visibility: Step::NSItemProviderRepresentationVisibilityAll) do |completion|
          # The provider asks on the thread that wants the data, and encoding a large one takes a
          # while.
          Thread.new { encode(completion, &jpeg) }
          nil
        end
      end)
    end

    # The provider has to hear of an end, or the order waits for good. No data is no picture.
    def self.encode(completion)
      data = nil
      data = yield
    rescue StandardError => e
      Step.unhandled_exception_handler.call(e)
    ensure
      completion.call(data || Step::NSData.data, nil)
    end
    private_class_method :encode

    def initialize(provider)
      @provider = provider
      @progress = nil
    end

    # Calls the block once, on the main thread, with the bytes that an order keeps, or with nil
    # and why there are none, by a name. What the provider says of a failure is about types of data.
    def bring(&arrived)
      return arrived.call(nil, :not_a_picture) unless @provider&.has_item_conforming_to_type_identifier(TYPE)

      @progress = @provider.load_file_representation_for_type_identifier(TYPE) do |url, error|
        # This is on a thread of the provider's, so the screens go on while ImageIO works. The
        # file is gone once the block returns.
        bytes = nil
        begin
          bytes = url && KeptPicture.of(url)
        ensure
          # Also after a fault, or the order would wait for good.
          trouble = (error ? :not_loaded : :not_a_picture) unless bytes
          Step.on_main_async { arrived.call(bytes, trouble) }
        end
      end
    end

    def stop = @progress&.cancel
  end
end
