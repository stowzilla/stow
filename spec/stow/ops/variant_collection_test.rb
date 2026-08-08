# frozen_string_literal: true

require "minitest/autorun"
require_relative "../../../lib/stow"

class VariantCollectionTest < Minitest::Test
  def test_creates_empty_collection
    collection = Stow::Ops::VariantCollection.new

    assert_equal 0, collection.size
    assert_nil collection.listing_id
  end

  def test_creates_collection_with_listing_id
    collection = Stow::Ops::VariantCollection.new(listing_id: "lst_abc123")

    assert_equal "lst_abc123", collection.listing_id
  end

  def test_add_variant
    collection = Stow::Ops::VariantCollection.new
    variant = collection.add(:original)

    assert_instance_of Stow::Ops::Variant, variant
    assert_equal :original, variant.name
    assert_equal 1, collection.size
  end

  def test_add_variant_with_dimensions
    collection = Stow::Ops::VariantCollection.new
    variant = collection.add(:medium, max_width: 800, max_height: 600)

    assert_equal 800, variant.max_width
    assert_equal 600, variant.max_height
  end

  def test_get_variant_by_name
    collection = Stow::Ops::VariantCollection.new
    collection.add(:original)
    collection.add(:thumbnail, max_width: 200, max_height: 200)

    assert_equal :original, collection[:original].name
    assert_equal :thumbnail, collection[:thumbnail].name
    assert_nil collection[:nonexistent]
  end

  def test_get_variant_with_string_name
    collection = Stow::Ops::VariantCollection.new
    collection.add(:original)

    assert_equal :original, collection["original"].name
  end

  def test_variant_names
    collection = Stow::Ops::VariantCollection.new
    collection.add(:original)
    collection.add(:medium)
    collection.add(:thumbnail)

    assert_equal [:original, :medium, :thumbnail], collection.variant_names
  end

  def test_enumerable
    collection = Stow::Ops::VariantCollection.new
    collection.add(:original)
    collection.add(:thumbnail)

    names = collection.map(&:name)
    assert_equal [:original, :thumbnail], names
  end

  def test_download_all_zips_requires_output_dir
    collection = Stow::Ops::VariantCollection.new

    assert_raises(ArgumentError) { collection.download_all_zips(output_dir: nil) }
    assert_raises(ArgumentError) { collection.download_all_zips(output_dir: "") }
  end

  def test_download_all_zips_skips_empty_variants
    collection = Stow::Ops::VariantCollection.new(listing_id: "lst_abc")
    collection.add(:original)
    collection.add(:thumbnail)
    # Both variants are empty — should return empty hash without error

    results = collection.download_all_zips(output_dir: "/tmp")
    assert_equal({}, results)
  end

  def test_download_zip_raises_for_unknown_variant
    collection = Stow::Ops::VariantCollection.new

    assert_raises(ArgumentError) do
      collection.download_zip(name: :nonexistent, output_dir: "/tmp")
    end
  end
end
