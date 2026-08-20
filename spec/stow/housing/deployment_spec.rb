# frozen_string_literal: true

require "minitest/autorun"
require "date"
require_relative "../../../lib/stow"

class DeploymentTest < Minitest::Test
  def setup
    @valid_attrs = {
      organization_id: "org_acme",
      unit_id: "unit_101",
      guest_name: "Alice Smith",
      move_in_date: Date.new(2026, 9, 1),
      move_out_date: Date.new(2026, 9, 30)
    }
  end

  # ============================================
  # Initialization Tests
  # ============================================

  def test_creates_deployment_with_required_attributes
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)

    assert_equal "org_acme", deployment.organization_id
    assert_equal "unit_101", deployment.unit_id
    assert_equal "Alice Smith", deployment.guest_name
    assert_equal Date.new(2026, 9, 1), deployment.move_in_date
    assert_equal Date.new(2026, 9, 30), deployment.move_out_date
  end

  def test_generates_id_when_not_provided
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)
    assert deployment.id.start_with?("deploy_")
    assert_equal 23, deployment.id.length # "deploy_" (7) + 16 hex chars
  end

  def test_uses_provided_id
    deployment = Stow::Housing::Deployment.new(**@valid_attrs, id: "custom_id_123")
    assert_equal "custom_id_123", deployment.id
  end

  def test_sets_optional_attributes
    deployment = Stow::Housing::Deployment.new(
      **@valid_attrs,
      property_id: "prop_downtown",
      guest_email: "alice@example.com",
      guest_phone: "+1-555-123-4567",
      notes: "VIP guest",
      metadata: { source: "booking_api" }
    )

    assert_equal "prop_downtown", deployment.property_id
    assert_equal "alice@example.com", deployment.guest_email
    assert_equal "+1-555-123-4567", deployment.guest_phone
    assert_equal "VIP guest", deployment.notes
    assert_equal({ source: "booking_api" }, deployment.metadata)
  end

  def test_sets_timestamps_on_creation
    before = Time.now
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)
    after = Time.now

    assert deployment.created_at >= before
    assert deployment.created_at <= after
    assert_equal deployment.created_at, deployment.updated_at
  end

  def test_initializes_metadata_to_empty_hash
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)
    assert_equal({}, deployment.metadata)
  end

  # ============================================
  # Validation Tests
  # ============================================

  def test_requires_organization_id
    error = assert_raises(Stow::Housing::ValidationError) do
      Stow::Housing::Deployment.new(**@valid_attrs.merge(organization_id: nil))
    end
    assert_match(/organization_id is required/, error.message)
  end

  def test_requires_unit_id
    error = assert_raises(Stow::Housing::ValidationError) do
      Stow::Housing::Deployment.new(**@valid_attrs.merge(unit_id: ""))
    end
    assert_match(/unit_id is required/, error.message)
  end

  def test_requires_guest_name
    error = assert_raises(Stow::Housing::ValidationError) do
      Stow::Housing::Deployment.new(**@valid_attrs.merge(guest_name: nil))
    end
    assert_match(/guest_name is required/, error.message)
  end

  def test_requires_move_in_date
    error = assert_raises(Stow::Housing::ValidationError) do
      Stow::Housing::Deployment.new(**@valid_attrs.merge(move_in_date: nil))
    end
    assert_match(/move_in_date is required/, error.message)
  end

  def test_requires_move_out_date
    error = assert_raises(Stow::Housing::ValidationError) do
      Stow::Housing::Deployment.new(**@valid_attrs.merge(move_out_date: nil))
    end
    assert_match(/move_out_date is required/, error.message)
  end

  def test_move_out_must_be_after_move_in
    error = assert_raises(Stow::Housing::ValidationError) do
      Stow::Housing::Deployment.new(**@valid_attrs.merge(
        move_in_date: Date.new(2026, 9, 30),
        move_out_date: Date.new(2026, 9, 1)
      ))
    end
    assert_match(/move_out_date must be after move_in_date/, error.message)
  end

  def test_same_day_move_in_out_is_invalid
    error = assert_raises(Stow::Housing::ValidationError) do
      Stow::Housing::Deployment.new(**@valid_attrs.merge(
        move_in_date: Date.new(2026, 9, 15),
        move_out_date: Date.new(2026, 9, 15)
      ))
    end
    assert_match(/move_out_date must be after move_in_date/, error.message)
  end

  # ============================================
  # State Machine Tests
  # ============================================

  def test_initial_state_is_pending
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)
    assert_equal :pending, deployment.status
    assert deployment.pending?
  end

  def test_state_query_methods
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)
    assert deployment.pending?
    refute deployment.active?
    refute deployment.recovered?
    refute deployment.cancelled?
  end

  def test_activate_transition
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)

    assert deployment.can_activate?
    deployment.activate!

    assert deployment.active?
    refute deployment.pending?
  end

  def test_activate_sets_activated_at
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)
    before = Time.now
    deployment.activate!
    after = Time.now

    assert deployment.activated_at >= before
    assert deployment.activated_at <= after
  end

  def test_recover_transition
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)
    deployment.activate!
    deployment.recover!

    assert deployment.recovered?
    refute deployment.active?
  end

  def test_recover_sets_recovered_at
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)
    deployment.activate!
    deployment.recover!

    assert_instance_of Time, deployment.recovered_at
  end

  def test_cancel_transition
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)
    deployment.cancel!(reason: "Guest cancelled booking")

    assert deployment.cancelled?
    assert_equal "Guest cancelled booking", deployment.cancellation_reason
  end

  def test_cancel_sets_cancelled_at
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)
    deployment.cancel!

    assert_instance_of Time, deployment.cancelled_at
  end

  def test_cannot_activate_from_active
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)
    deployment.activate!

    refute deployment.can_activate?
    assert_raises(Stow::StateMachine::InvalidTransitionError) do
      deployment.activate!
    end
  end

  def test_cannot_recover_from_pending
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)

    refute deployment.can_recover?
    assert_raises(Stow::StateMachine::InvalidTransitionError) do
      deployment.recover!
    end
  end

  def test_cannot_cancel_from_active
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)
    deployment.activate!

    refute deployment.can_cancel?
    assert_raises(Stow::StateMachine::InvalidTransitionError) do
      deployment.cancel!
    end
  end

  def test_available_transitions_from_pending
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)
    transitions = deployment.available_transitions

    assert_includes transitions, :activate
    assert_includes transitions, :cancel
    refute_includes transitions, :recover
  end

  def test_available_transitions_from_active
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)
    deployment.activate!
    transitions = deployment.available_transitions

    assert_includes transitions, :recover
    refute_includes transitions, :activate
    refute_includes transitions, :cancel
  end

  def test_no_transitions_from_recovered
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)
    deployment.activate!
    deployment.recover!

    assert_empty deployment.available_transitions
  end

  def test_no_transitions_from_cancelled
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)
    deployment.cancel!

    assert_empty deployment.available_transitions
  end

  # ============================================
  # Helper Method Tests
  # ============================================

  def test_duration_days
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)
    assert_equal 29, deployment.duration_days
  end

  def test_terminal_state
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)
    refute deployment.terminal?

    deployment.activate!
    refute deployment.terminal?

    deployment.recover!
    assert deployment.terminal?
  end

  def test_terminal_when_cancelled
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)
    deployment.cancel!
    assert deployment.terminal?
  end

  def test_occupying
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)
    refute deployment.occupying?

    deployment.activate!
    assert deployment.occupying?

    deployment.recover!
    refute deployment.occupying?
  end

  def test_partition_key
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)
    assert_equal "ORG#org_acme", deployment.partition_key
  end

  def test_sort_key
    deployment = Stow::Housing::Deployment.new(**@valid_attrs, id: "deploy_abc123")
    assert_equal "DEPLOY#deploy_abc123", deployment.sort_key
  end

  # ============================================
  # Update Tests
  # ============================================

  def test_update_guest_info
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)
    original_updated_at = deployment.updated_at

    sleep 0.01 # Ensure time difference
    deployment.update(
      guest_name: "Bob Jones",
      guest_email: "bob@example.com",
      guest_phone: "+1-555-999-8888"
    )

    assert_equal "Bob Jones", deployment.guest_name
    assert_equal "bob@example.com", deployment.guest_email
    assert_equal "+1-555-999-8888", deployment.guest_phone
    assert deployment.updated_at > original_updated_at
  end

  def test_update_move_in_date_when_pending
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)
    deployment.update(move_in_date: Date.new(2026, 9, 5))

    assert_equal Date.new(2026, 9, 5), deployment.move_in_date
  end

  def test_cannot_update_move_in_date_when_active
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)
    deployment.activate!

    error = assert_raises(Stow::Housing::ImmutableAttributeError) do
      deployment.update(move_in_date: Date.new(2026, 9, 5))
    end
    assert_match(/Cannot change move_in_date after activation/, error.message)
  end

  def test_update_move_out_date
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)
    deployment.activate!
    deployment.update(move_out_date: Date.new(2026, 10, 15))

    assert_equal Date.new(2026, 10, 15), deployment.move_out_date
  end

  def test_update_merges_metadata
    deployment = Stow::Housing::Deployment.new(**@valid_attrs, metadata: { a: 1 })
    deployment.update(metadata: { b: 2 })

    assert_equal({ a: 1, b: 2 }, deployment.metadata)
  end

  def test_update_returns_self
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)
    result = deployment.update(guest_name: "New Name")

    assert_same deployment, result
  end

  # ============================================
  # Serialization Tests
  # ============================================

  def test_to_h
    deployment = Stow::Housing::Deployment.new(
      **@valid_attrs,
      id: "deploy_test123",
      property_id: "prop_1",
      guest_email: "test@example.com",
      notes: "Test notes"
    )

    hash = deployment.to_h

    assert_equal "deploy_test123", hash[:id]
    assert_equal "org_acme", hash[:organization_id]
    assert_equal "unit_101", hash[:unit_id]
    assert_equal "prop_1", hash[:property_id]
    assert_equal "Alice Smith", hash[:guest_name]
    assert_equal "test@example.com", hash[:guest_email]
    assert_equal "2026-09-01", hash[:move_in_date]
    assert_equal "2026-09-30", hash[:move_out_date]
    assert_equal :pending, hash[:status]
    assert_equal "Test notes", hash[:notes]
  end

  def test_to_h_excludes_nil_values
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)
    hash = deployment.to_h

    refute hash.key?(:guest_email)
    refute hash.key?(:guest_phone)
    refute hash.key?(:property_id)
    refute hash.key?(:activated_at)
  end

  def test_from_h
    data = {
      id: "deploy_restored",
      organization_id: "org_restored",
      unit_id: "unit_restored",
      property_id: "prop_restored",
      guest_name: "Restored Guest",
      guest_email: "restored@example.com",
      move_in_date: "2026-10-01",
      move_out_date: "2026-10-31",
      status: "active",
      notes: "Restored notes",
      metadata: { restored: true },
      created_at: "2026-09-15T10:00:00Z",
      activated_at: "2026-10-01T14:00:00Z"
    }

    deployment = Stow::Housing::Deployment.from_h(data)

    assert_equal "deploy_restored", deployment.id
    assert_equal "org_restored", deployment.organization_id
    assert_equal "unit_restored", deployment.unit_id
    assert_equal "prop_restored", deployment.property_id
    assert_equal "Restored Guest", deployment.guest_name
    assert_equal "restored@example.com", deployment.guest_email
    assert_equal Date.new(2026, 10, 1), deployment.move_in_date
    assert_equal Date.new(2026, 10, 31), deployment.move_out_date
    assert_equal :active, deployment.status
    assert_equal "Restored notes", deployment.notes
    assert_equal({ restored: true }, deployment.metadata)
    assert_instance_of Time, deployment.created_at
    assert_instance_of Time, deployment.activated_at
  end

  def test_from_h_with_string_keys
    data = {
      "id" => "deploy_string",
      "organization_id" => "org_string",
      "unit_id" => "unit_string",
      "guest_name" => "String Guest",
      "move_in_date" => "2026-11-01",
      "move_out_date" => "2026-11-30",
      "status" => "pending"
    }

    deployment = Stow::Housing::Deployment.from_h(data)

    assert_equal "deploy_string", deployment.id
    assert_equal :pending, deployment.status
  end

  def test_roundtrip_serialization
    original = Stow::Housing::Deployment.new(
      **@valid_attrs,
      property_id: "prop_rt",
      guest_email: "rt@example.com",
      notes: "Roundtrip test"
    )
    original.activate!

    restored = Stow::Housing::Deployment.from_h(original.to_h)

    assert_equal original.id, restored.id
    assert_equal original.organization_id, restored.organization_id
    assert_equal original.unit_id, restored.unit_id
    assert_equal original.guest_name, restored.guest_name
    assert_equal original.move_in_date, restored.move_in_date
    assert_equal original.status, restored.status
    assert_equal original.notes, restored.notes
  end

  # ============================================
  # Full Lifecycle Test
  # ============================================

  def test_full_deployment_lifecycle
    # 1. Create deployment
    deployment = Stow::Housing::Deployment.new(
      organization_id: "org_lifecycle",
      unit_id: "unit_lc_101",
      property_id: "prop_downtown",
      guest_name: "Lifecycle Test Guest",
      guest_email: "lifecycle@example.com",
      move_in_date: Date.new(2026, 9, 1),
      move_out_date: Date.new(2026, 9, 30),
      notes: "Full lifecycle test"
    )

    assert deployment.pending?
    assert_nil deployment.activated_at

    # 2. Activate on move-in day
    deployment.activate!
    assert deployment.active?
    assert deployment.occupying?
    assert_instance_of Time, deployment.activated_at

    # 3. Update move-out date (extension)
    deployment.update(move_out_date: Date.new(2026, 10, 15))
    assert_equal Date.new(2026, 10, 15), deployment.move_out_date

    # 4. Recovery after move-out
    deployment.recover!
    assert deployment.recovered?
    assert deployment.terminal?
    refute deployment.occupying?
    assert_instance_of Time, deployment.recovered_at

    # 5. Verify no more transitions available
    assert_empty deployment.available_transitions

    # 6. Verify state history
    transitions = deployment.state_transitions
    assert_equal 2, transitions.length
    assert_equal :pending, transitions[0][:from]
    assert_equal :active, transitions[0][:to]
    assert_equal :active, transitions[1][:from]
    assert_equal :recovered, transitions[1][:to]
  end

  def test_cancellation_lifecycle
    deployment = Stow::Housing::Deployment.new(**@valid_attrs)

    # Cancel before activation
    deployment.cancel!(reason: "Guest found alternative accommodation")

    assert deployment.cancelled?
    assert deployment.terminal?
    assert_equal "Guest found alternative accommodation", deployment.cancellation_reason
    assert_instance_of Time, deployment.cancelled_at
    assert_nil deployment.activated_at
  end
end
