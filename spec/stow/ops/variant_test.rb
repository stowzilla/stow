# frozen_string_literal: true

require "minitest/autorun"
require_relative "../../../lib/stow"

class VariantTest < Minitest::Test
  def test_creates_variant_with_name
    variant = Stow::Ops::Variant.new(name: :thumbnail)

    assert_equal :thumbnail, variant.name
    assert_nil variant.max_width
    assert_nil variant.max_height
    assert_equal [], variant.files
  end

  def test_creates_variant_with_dimensions
    variant = Stow::Ops::Variant.new(name: :medium, max_width: 800, max_height: 600)

    assert_equal :medium, variant.name
    assert_equal 800, variant.max_width
    assert_equal 600, variant.max_height
  end

  def test_converts_string_name_to_symbol
    variant = Stow::Ops::Variant.new(name: "original")

    assert_equal :original, variant.name
  end

  def test_requires_name
    assert_raises(ArgumentError) { Stow::Ops::Variant.new(name: nil) }
    assert_raises(ArgumentError) { Stow::Ops::Variant.new(name: "") }
  end

  def test_add_file
    variant = Stow::Ops::Variant.new(name: :original)
    result = variant.add_file("/photos/img1.jpg")

    assert_equal ["/photos/img1.jpg"], variant.files
    assert_same variant, result # chainable
  end

  def test_add_file_requires_path
    variant = Stow::Ops::Variant.new(name: :original)

    assert_raises(ArgumentError) { variant.add_file(nil) }
    assert_raises(ArgumentError) { variant.add_file("") }
  end

  def test_add_multiple_files
    variant = Stow::Ops::Variant.new(name: :original)
    variant.add_file("/photos/img1.jpg")
    variant.add_file("/photos/img2.jpg")

    assert_equal ["/photos/img1.jpg", "/photos/img2.jpg"], variant.files
  end

  def test_to_zip_raises_when_empty
    variant = Stow::Ops::Variant.new(name: :thumbnail)

    error = assert_raises(Stow::Ops::Variant::EmptyVariantError) do
      variant.to_zip("/tmp/out.zip")
    end

    assert_match(/thumbnail/, error.message)
    assert_match(/no files have been added/, error.message)
  end

  def test_to_zip_raises_without_output_path
    variant = Stow::Ops::Variant.new(name: :original)
    variant.add_file("/photos/img1.jpg")

    assert_raises(ArgumentError) { variant.to_zip(nil) }
    assert_raises(ArgumentError) { variant.to_zip("") }
  end

  def test_zip_filename_without_listing_id
    variant = Stow::Ops::Variant.new(name: :thumbnail)

    assert_equal "thumbnail.zip", variant.zip_filename
  end

  def test_zip_filename_with_listing_id
    variant = Stow::Ops::Variant.new(name: :thumbnail)

    assert_equal "lst_abc123-thumbnail.zip", variant.zip_filename(listing_id: "lst_abc123")
  end
end
