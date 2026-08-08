# frozen_string_literal: true

require "minitest/autorun"
require_relative "../../../lib/stow"

class CustomerActionTest < Minitest::Test
  def test_creates_action_with_required_fields
    action = Stow::Ops::CustomerAction.new(
      customer_id: "cust_123",
      action_type: :request_listing
    )

    assert_equal "cust_123", action.customer_id
    assert_equal :request_listing, action.action_type
    assert_instance_of Time, action.performed_at
    assert_equal({}, action.metadata)
  end

  def test_requires_customer_id
    assert_raises(ArgumentError) do
      Stow::Ops::CustomerAction.new(customer_id: "", action_type: :request_listing)
    end

    assert_raises(ArgumentError) do
      Stow::Ops::CustomerAction.new(customer_id: nil, action_type: :request_listing)
    end
  end

  def test_requires_action_type
    assert_raises(ArgumentError) do
      Stow::Ops::CustomerAction.new(customer_id: "cust_123", action_type: nil)
    end
  end

  def test_enables_listing_creation_for_qualifying_actions
    %i[request_listing approve_terms submit_intake_form].each do |action_type|
      action = Stow::Ops::CustomerAction.new(
        customer_id: "cust_123",
        action_type: action_type
      )
      assert action.enables_listing_creation?, "Expected #{action_type} to enable listing creation"
    end
  end

  def test_does_not_enable_listing_creation_for_non_qualifying_actions
    action = Stow::Ops::CustomerAction.new(
      customer_id: "cust_123",
      action_type: :view_page
    )
    refute action.enables_listing_creation?
  end

  def test_metadata_is_frozen
    action = Stow::Ops::CustomerAction.new(
      customer_id: "cust_123",
      action_type: :request_listing,
      metadata: { source: "web" }
    )
    assert action.metadata.frozen?
    assert_equal({ source: "web" }, action.metadata)
  end
end
