# frozen_string_literal: true

require "minitest/autorun"
require_relative "../../../lib/stow"

class ListingPolicyTest < Minitest::Test
  def setup
    @qualifying_action = Stow::Ops::CustomerAction.new(
      customer_id: "cust_123",
      action_type: :request_listing
    )
    @non_qualifying_action = Stow::Ops::CustomerAction.new(
      customer_id: "cust_123",
      action_type: :view_page
    )
  end

  def test_cannot_create_listing_without_any_actions
    policy = Stow::Ops::ListingPolicy.new

    refute policy.can_create_listing?(customer_id: "cust_123")
  end

  def test_cannot_create_listing_with_only_non_qualifying_actions
    policy = Stow::Ops::ListingPolicy.new(customer_actions: [@non_qualifying_action])

    refute policy.can_create_listing?(customer_id: "cust_123")
  end

  def test_can_create_listing_with_qualifying_action
    policy = Stow::Ops::ListingPolicy.new(customer_actions: [@qualifying_action])

    assert policy.can_create_listing?(customer_id: "cust_123")
  end

  def test_cannot_create_listing_for_different_customer
    policy = Stow::Ops::ListingPolicy.new(customer_actions: [@qualifying_action])

    refute policy.can_create_listing?(customer_id: "cust_456")
  end

  def test_create_listing_raises_without_qualifying_action
    policy = Stow::Ops::ListingPolicy.new

    error = assert_raises(Stow::Ops::ListingPolicy::CustomerActionRequired) do
      policy.create_listing!(customer_id: "cust_123", title: "Test")
    end

    assert_match(/cust_123/, error.message)
    assert_match(/no qualifying customer action found/, error.message)
  end

  def test_create_listing_raises_with_non_qualifying_action
    policy = Stow::Ops::ListingPolicy.new(customer_actions: [@non_qualifying_action])

    assert_raises(Stow::Ops::ListingPolicy::CustomerActionRequired) do
      policy.create_listing!(customer_id: "cust_123", title: "Test")
    end
  end

  def test_create_listing_succeeds_with_qualifying_action
    policy = Stow::Ops::ListingPolicy.new(customer_actions: [@qualifying_action])

    listing = policy.create_listing!(
      customer_id: "cust_123",
      title: "Storage Unit A1",
      description: "10x10 unit"
    )

    assert_instance_of Stow::Ops::Listing, listing
    assert_equal "cust_123", listing.customer_id
    assert_equal "Storage Unit A1", listing.title
    assert_equal "10x10 unit", listing.description
    assert_equal @qualifying_action, listing.customer_action
  end

  def test_record_action_enables_listing_creation
    policy = Stow::Ops::ListingPolicy.new

    refute policy.can_create_listing?(customer_id: "cust_123")

    policy.record_action(@qualifying_action)

    assert policy.can_create_listing?(customer_id: "cust_123")
  end

  def test_record_action_returns_self_for_chaining
    policy = Stow::Ops::ListingPolicy.new
    result = policy.record_action(@qualifying_action)

    assert_same policy, result
  end

  def test_each_qualifying_action_type_enables_listing_creation
    %i[request_listing approve_terms submit_intake_form].each do |action_type|
      action = Stow::Ops::CustomerAction.new(
        customer_id: "cust_123",
        action_type: action_type
      )
      policy = Stow::Ops::ListingPolicy.new(customer_actions: [action])

      assert policy.can_create_listing?(customer_id: "cust_123"),
             "Expected #{action_type} to enable listing creation"
    end
  end
end
