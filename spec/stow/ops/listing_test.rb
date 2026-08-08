# frozen_string_literal: true

require "minitest/autorun"
require_relative "../../../lib/stow"

class ListingTest < Minitest::Test
  def setup
    @action = Stow::Ops::CustomerAction.new(
      customer_id: "cust_123",
      action_type: :request_listing
    )
  end

  def test_creates_listing_with_required_fields
    listing = Stow::Ops::Listing.new(
      customer_id: "cust_123",
      title: "Storage Unit A1",
      customer_action: @action
    )

    assert_equal "cust_123", listing.customer_id
    assert_equal "Storage Unit A1", listing.title
    assert_equal "", listing.description
    assert_equal @action, listing.customer_action
    assert listing.id.start_with?("lst_")
    assert_instance_of Time, listing.created_at
  end

  def test_creates_listing_with_description
    listing = Stow::Ops::Listing.new(
      customer_id: "cust_123",
      title: "Storage Unit A1",
      description: "10x10 climate controlled",
      customer_action: @action
    )

    assert_equal "10x10 climate controlled", listing.description
  end

  def test_requires_customer_id
    assert_raises(ArgumentError) do
      Stow::Ops::Listing.new(customer_id: "", title: "Test", customer_action: @action)
    end

    assert_raises(ArgumentError) do
      Stow::Ops::Listing.new(customer_id: nil, title: "Test", customer_action: @action)
    end
  end

  def test_requires_title
    assert_raises(ArgumentError) do
      Stow::Ops::Listing.new(customer_id: "cust_123", title: "", customer_action: @action)
    end

    assert_raises(ArgumentError) do
      Stow::Ops::Listing.new(customer_id: "cust_123", title: nil, customer_action: @action)
    end
  end

  def test_requires_customer_action
    assert_raises(ArgumentError) do
      Stow::Ops::Listing.new(customer_id: "cust_123", title: "Test", customer_action: nil)
    end
  end

  def test_generates_unique_ids
    listing1 = Stow::Ops::Listing.new(customer_id: "cust_123", title: "A", customer_action: @action)
    listing2 = Stow::Ops::Listing.new(customer_id: "cust_123", title: "B", customer_action: @action)

    refute_equal listing1.id, listing2.id
  end

  def test_has_variant_collection
    listing = Stow::Ops::Listing.new(
      customer_id: "cust_123",
      title: "Storage Unit A1",
      customer_action: @action
    )

    assert_instance_of Stow::Ops::VariantCollection, listing.variants
    assert_equal listing.id, listing.variants.listing_id
    assert_equal 0, listing.variants.size
  end

  def test_add_variants_to_listing
    listing = Stow::Ops::Listing.new(
      customer_id: "cust_123",
      title: "Storage Unit A1",
      customer_action: @action
    )

    listing.variants.add(:original)
    listing.variants.add(:thumbnail, max_width: 200, max_height: 200)

    assert_equal 2, listing.variants.size
    assert_equal [:original, :thumbnail], listing.variants.variant_names
  end
end
