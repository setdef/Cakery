# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

# A picture that somebody chose, as ImageIO and Foundation bring it, with pictures that this
# test makes, and no window.
require "minitest/autorun"
require "tmpdir"
require_relative "../lib/screens/apple/chosen_picture"
require_relative "nothing_unheard"

class ChosenPictureTest < Minitest::Test
  # Three turns of a quarter of what is stored, as an iPhone's camera writes it when somebody
  # holds it upright.
  UPRIGHT = 6

  def setup
    Step.framework("CoreGraphics")
    @folder = Dir.mktmpdir
  end

  def teardown = FileUtils.rm_rf(@folder)

  # A picture whose left half is red and whose right half is blue, in a file.
  def picture(name, type, width, height, **properties)
    space = Step.cg_color_space_create_with_name(Step.kCGColorSpaceSRGB)
    context = Step.cg_bitmap_context_create(nil, width, height, 8, 0, space, Step::KCGImageAlphaPremultipliedLast)
    [[0, [1.0, 0.0, 0.0]], [width / 2, [0.0, 0.0, 1.0]]].each do |left, (red, green, blue)|
      Step.cg_context_set_rgb_fill_color(context, red, green, blue, 1.0)
      Step.cg_context_fill_rect(context, Step::CGRect[left, 0, width / 2, height])
    end
    File.join(@folder, name).tap do |path|
      file = Step.cg_image_destination_create_with_url(Step::NSURL.file_url_with_path(path), type, 1, nil)
      Step.cg_image_destination_add_image(file, Step.cg_bitmap_context_create_image(context), properties)

      assert Step.cg_image_destination_finalize(file), "#{type} wasn't written"
    end
  end

  # What a chosen picture brings, as the screen's thread gets it.
  def bring(chosen)
    got = nil
    chosen.bring { |bytes, trouble| got = [bytes, trouble, Step::NSThread.is_main_thread] }
    1000.times { turn unless got }

    assert got, "nothing arrived"
    assert got.pop, "it arrived on another thread than the screens'"
    got
  end

  # What the block raises on another thread than the screens' still ends in a word there, and
  # reaches whoever looks into faults.
  def bring_past_a_fault(chosen)
    got = []
    chosen.bring { |*arrived| got << arrived }
    500.times { turn if got.empty? || NothingUnheard::RAISED.empty? }

    assert_equal [[nil, :not_a_picture]], got
    assert_equal ["a fault"], NothingUnheard.take.map(&:message)
  end

  def turn = Step.cf_run_loop_run_in_mode(Step::KCFRunLoopDefaultMode, 0.01, false)
  def source(bytes) = Step.cg_image_source_create_with_data(Step::NSData.data_with_bytes(bytes, length: bytes.bytesize), nil)

  def properties(bytes) = Step.cg_image_source_copy_properties_at_index(source(bytes), 0, nil).to_h.transform_keys(&:to_s)

  # Its format, width, and height, with the parts of it that say where it was taken.
  def described(bytes)
    found = properties(bytes)
    [Step.cg_image_source_get_type(source(bytes)).to_s, found["PixelWidth"].to_i, found["PixelHeight"].to_i, found.keys.grep(/GPS/)]
  end

  # The place where a photo was taken goes with it to iCloud and to guests otherwise.
  def place
    { Step::KCGImagePropertyGPSDictionary => { Step::KCGImagePropertyGPSLatitude => 37.5, Step::KCGImagePropertyGPSLatitudeRef => "N", Step::KCGImagePropertyGPSLongitude => 92.8, Step::KCGImagePropertyGPSLongitudeRef => "W" } }
  end

  def test_a_large_photo_of_an_iphone_arrives_upright_smaller_and_without_the_place
    path = picture("cake.heic", "public.heic", 4000, 3000, Step::KCGImagePropertyOrientation => UPRIGHT, **place)

    assert_equal ["{GPS}"], described(File.binread(path)).last, "the picture that the test made has no place"
    bytes, trouble = bring(Bakery::ChosenPicture.file(path))

    assert_nil trouble
    assert_equal ["public.jpeg", 1200, 1600, []], described(bytes)
  end

  def test_nothing_of_what_it_was_taken_with_arrives
    camera = { Step::KCGImagePropertyTIFFDictionary => { Step::KCGImagePropertyTIFFMake => "Apple", Step::KCGImagePropertyTIFFModel => "A Phone" },
               Step::KCGImagePropertyExifDictionary => { Step::KCGImagePropertyExifLensModel => "A Lens", Step::KCGImagePropertyExifDateTimeOriginal => "2027:03:01 09:00:00" } }
    path = picture("a.jpg", "public.jpeg", 3200, 1600, **camera)
    taken = ->(bytes) { properties(bytes).values_at("{TIFF}", "{Exif}").compact.flat_map { |one| one.to_h.keys.map(&:to_s) } & %w[Make Model LensModel DateTimeOriginal] }

    assert_equal %w[DateTimeOriginal LensModel Make Model], taken.(File.binread(path)).sort, "the picture that the test made has none of it"
    bytes, = bring(Bakery::ChosenPicture.file(path))

    assert_empty taken.(bytes)
  end

  def test_each_format_arrives_and_a_small_one_stays_as_large_as_it_was
    { "a.jpg" => "public.jpeg", "a.png" => "public.png", "a.tiff" => "public.tiff", "a.heic" => "public.heic" }.each do |name, type|
      bytes, trouble = bring(Bakery::ChosenPicture.file(picture(name, type, 40, 20, **place)))

      assert_equal [nil, ["public.jpeg", 40, 20, []]], [trouble, described(bytes)], name
    end
  end

  def test_a_photo_from_the_camera_arrives_in_the_same_way
    data = Step::NSData.data_with_contents_of_file(picture("a.jpg", "public.jpeg", 3200, 1600, **place))
    on_main = nil
    bytes, = bring(Bakery::ChosenPicture.encoded do
      on_main = Step::NSThread.is_main_thread
      data
    end)

    refute on_main, "the screens waited while it was encoded"

    assert_equal ["public.jpeg", 1600, 800, []], described(bytes)
  end

  def test_what_is_no_picture_says_so
    text = File.join(@folder, "notes.txt").tap { |path| File.write(path, "two tiers") }
    half = File.join(@folder, "half.jpg").tap { |path| File.binwrite(path, "not a picture at all") }

    [text, half, File.join(@folder, "gone.jpg")].each do |path|
      assert_equal [nil, :not_a_picture], bring(Bakery::ChosenPicture.file(path)), path
    end
  end

  # A stand-in for a photo that is still in iCloud: its bytes never come.
  def in_icloud(&cancelled)
    Step::NSItemProvider.new.tap do |provider|
      provider.register_data_representation_for_type_identifier("public.jpeg", visibility: Step::NSItemProviderRepresentationVisibilityAll) do |completion|
        # It is kept so that nobody takes the load for abandoned.
        @completion = completion
        Step::NSProgress.discrete_progress_with_total_unit_count(10).tap do |progress|
          progress.completed_unit_count = 3
          progress.cancellation_handler = cancelled
        end
      end
    end
  end

  def test_a_fault_as_a_picture_is_shrunk_leaves_none_on_its_way
    path = picture("a.jpg", "public.jpeg", 40, 20)
    shrink = Bakery::KeptPicture.method(:of)
    Bakery::KeptPicture.define_singleton_method(:of) { |_url| raise "a fault" }

    bring_past_a_fault(Bakery::ChosenPicture.file(path))
  ensure
    Bakery::KeptPicture.define_singleton_method(:of, shrink) if shrink
  end

  def test_a_fault_as_a_photo_of_the_camera_is_encoded_leaves_none_on_its_way
    bring_past_a_fault(Bakery::ChosenPicture.encoded { raise "a fault" })
  end

  def test_one_that_does_not_come_from_icloud_says_so
    provider = Step::NSItemProvider.new
    provider.register_data_representation_for_type_identifier("public.jpeg", visibility: Step::NSItemProviderRepresentationVisibilityAll) do |completion|
      completion.call(nil, Step::NSError.error_with_domain("NSURLErrorDomain", code: -1009, user_info: nil))
      nil
    end

    assert_equal [nil, :not_loaded], bring(Bakery::ChosenPicture.new(provider))
  end

  def test_one_that_takes_long_says_how_far_it_is_and_can_be_left
    left = false
    chosen = Bakery::ChosenPicture.new(in_icloud { left = true })
    got = []

    assert_nil chosen.progress
    chosen.bring { |*arrived| got << arrived }
    100.times { turn unless chosen.progress.fraction_completed.positive? }

    assert_operator chosen.progress.fraction_completed, :>, 0
    assert_empty got
    chosen.stop
    100.times { turn unless left && !got.empty? }

    assert left, "nothing told what loads it"
    assert_nil got.first&.first
  end
end
