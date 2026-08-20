# frozen_string_literal: true

require "securerandom"
require "time"
require_relative "../state_machine"

module Stow
  module Housing
    # Represents a deployment of a furnished unit to a guest.
    #
    # A deployment tracks the full lifecycle of a guest's stay in a furnished unit,
    # from initial booking through move-in, active stay, and final recovery of
    # the unit.
    #
    # ## Lifecycle States
    #
    # - **pending**: Initial state after creation. Unit is reserved but guest has
    #   not moved in yet. Allows preparation activities like pre-move-in inspections.
    #
    # - **active**: Guest has moved in and is currently occupying the unit.
    #   This is the primary operating state during the stay.
    #
    # - **recovered**: Guest has moved out and the unit has been recovered
    #   (post-stay inspection completed, items reconciled). Terminal state.
    #
    # - **cancelled**: The deployment was cancelled before activation.
    #   Terminal state (cannot be reactivated).
    #
    # ## State Transitions
    #
    #   pending → active (via activate!)
    #   pending → cancelled (via cancel!)
    #   active → recovered (via recover!)
    #
    # @example Creating and activating a deployment
    #   deployment = Stow::Housing::Deployment.new(
    #     organization_id: "org_acme",
    #     unit_id: "unit_101",
    #     guest_name: "Alice Smith",
    #     move_in_date: Date.new(2026, 9, 1),
    #     move_out_date: Date.new(2026, 9, 30)
    #   )
    #
    #   deployment.pending? # => true
    #   deployment.activate!
    #   deployment.active? # => true
    #
    # @example Checking available transitions
    #   deployment.available_transitions # => [:activate, :cancel]
    #   deployment.can_activate? # => true
    #   deployment.can_recover? # => false
    #
    class Deployment
      include StateMachine

      attr_reader :id, :organization_id, :unit_id, :property_id
      attr_reader :guest_name, :guest_email, :guest_phone
      attr_reader :move_in_date, :move_out_date
      attr_reader :notes, :metadata
      attr_reader :created_at, :updated_at
      attr_reader :activated_at, :recovered_at, :cancelled_at
      attr_reader :cancellation_reason

      state_machine :status do
        state :pending, initial: true
        state :active
        state :recovered
        state :cancelled

        transition :activate,
                   from: :pending,
                   to: :active,
                   guard: :can_be_activated?,
                   after: :record_activation

        transition :recover,
                   from: :active,
                   to: :recovered,
                   after: :record_recovery

        transition :do_cancel,
                   from: :pending,
                   to: :cancelled,
                   after: :record_cancellation
      end

      # Create a new deployment.
      #
      # @param organization_id [String] the owning organization ID (required for tenant isolation)
      # @param unit_id [String] the unit being deployed to
      # @param property_id [String, nil] the property containing the unit (optional, for denormalization)
      # @param guest_name [String] the guest's name
      # @param guest_email [String, nil] the guest's email
      # @param guest_phone [String, nil] the guest's phone number
      # @param move_in_date [Date] expected move-in date
      # @param move_out_date [Date] expected move-out date
      # @param notes [String, nil] optional notes about the deployment
      # @param metadata [Hash, nil] optional custom metadata
      # @param id [String, nil] the deployment ID (auto-generated if not provided)
      def initialize(
        organization_id:,
        unit_id:,
        guest_name:,
        move_in_date:,
        move_out_date:,
        property_id: nil,
        guest_email: nil,
        guest_phone: nil,
        notes: nil,
        metadata: nil,
        id: nil
      )
        @id = id || generate_id
        @organization_id = organization_id
        @unit_id = unit_id
        @property_id = property_id
        @guest_name = guest_name
        @guest_email = guest_email
        @guest_phone = guest_phone
        @move_in_date = move_in_date
        @move_out_date = move_out_date
        @notes = notes
        @metadata = metadata || {}
        @created_at = Time.now
        @updated_at = @created_at

        initialize_state_machine(:status)

        validate!
      end

      # Update mutable attributes.
      #
      # @param guest_name [String, nil] new guest name
      # @param guest_email [String, nil] new guest email
      # @param guest_phone [String, nil] new guest phone
      # @param move_in_date [Date, nil] new move-in date (only allowed when pending)
      # @param move_out_date [Date, nil] new move-out date
      # @param notes [String, nil] new notes
      # @param metadata [Hash, nil] metadata to merge
      # @return [self]
      def update(
        guest_name: nil,
        guest_email: nil,
        guest_phone: nil,
        move_in_date: nil,
        move_out_date: nil,
        notes: nil,
        metadata: nil
      )
        @guest_name = guest_name if guest_name
        @guest_email = guest_email if guest_email
        @guest_phone = guest_phone if guest_phone
        @notes = notes if notes
        @metadata = @metadata.merge(metadata) if metadata

        if move_in_date
          raise ImmutableAttributeError, "Cannot change move_in_date after activation" unless pending?

          @move_in_date = move_in_date
        end

        @move_out_date = move_out_date if move_out_date

        @updated_at = Time.now
        validate!
        self
      end

      # Cancel the deployment with a reason.
      #
      # @param reason [String] the cancellation reason
      # @return [Symbol] the new status (:cancelled)
      def cancel!(reason: nil)
        @cancellation_reason = reason
        do_cancel!
      end

      # Check if the deployment can be cancelled.
      #
      # @return [Boolean] true if cancellation is allowed
      def can_cancel?
        can_do_cancel?
      end

      # Remove the auto-generated available_transitions to replace with custom implementation
      remove_method :available_transitions

      # Get available transitions, mapping internal names to public names.
      #
      # @return [Array<Symbol>] list of available transition names
      def available_transitions
        machine = self.class.state_machine_for(:status)
        machine.transitions.select { |name, _| send(:"can_#{name}?") }.keys.map do |t|
          t == :do_cancel ? :cancel : t
        end
      end

      # Duration of the stay in days.
      #
      # @return [Integer] number of days between move-in and move-out
      def duration_days
        (move_out_date - move_in_date).to_i
      end

      # Whether the deployment is in a terminal state.
      #
      # @return [Boolean] true if recovered or cancelled
      def terminal?
        recovered? || cancelled?
      end

      # Whether the deployment is currently occupying the unit.
      #
      # @return [Boolean] true if active
      def occupying?
        active?
      end

      # The composite partition key for DynamoDB (organization-prefixed).
      #
      # @return [String] the partition key
      def partition_key
        "ORG##{organization_id}"
      end

      # The sort key for DynamoDB.
      #
      # @return [String] the sort key
      def sort_key
        "DEPLOY##{id}"
      end

      # Serialize to a hash for persistence.
      #
      # @return [Hash] the deployment as a hash
      def to_h
        {
          id: id,
          organization_id: organization_id,
          unit_id: unit_id,
          property_id: property_id,
          guest_name: guest_name,
          guest_email: guest_email,
          guest_phone: guest_phone,
          move_in_date: move_in_date&.iso8601,
          move_out_date: move_out_date&.iso8601,
          status: status,
          notes: notes,
          metadata: metadata,
          created_at: created_at&.iso8601,
          updated_at: updated_at&.iso8601,
          activated_at: activated_at&.iso8601,
          recovered_at: recovered_at&.iso8601,
          cancelled_at: cancelled_at&.iso8601,
          cancellation_reason: cancellation_reason
        }.compact
      end

      # Restore a deployment from a hash (e.g., from database).
      #
      # @param data [Hash] the serialized deployment data
      # @return [Deployment] a new Deployment instance
      def self.from_h(data)
        data = data.transform_keys(&:to_sym)

        deployment = allocate
        deployment.instance_variable_set(:@id, data[:id])
        deployment.instance_variable_set(:@organization_id, data[:organization_id])
        deployment.instance_variable_set(:@unit_id, data[:unit_id])
        deployment.instance_variable_set(:@property_id, data[:property_id])
        deployment.instance_variable_set(:@guest_name, data[:guest_name])
        deployment.instance_variable_set(:@guest_email, data[:guest_email])
        deployment.instance_variable_set(:@guest_phone, data[:guest_phone])
        deployment.instance_variable_set(:@move_in_date, parse_date(data[:move_in_date]))
        deployment.instance_variable_set(:@move_out_date, parse_date(data[:move_out_date]))
        deployment.instance_variable_set(:@status, data[:status]&.to_sym || :pending)
        deployment.instance_variable_set(:@notes, data[:notes])
        deployment.instance_variable_set(:@metadata, data[:metadata] || {})
        deployment.instance_variable_set(:@created_at, parse_time(data[:created_at]))
        deployment.instance_variable_set(:@updated_at, parse_time(data[:updated_at]))
        deployment.instance_variable_set(:@activated_at, parse_time(data[:activated_at]))
        deployment.instance_variable_set(:@recovered_at, parse_time(data[:recovered_at]))
        deployment.instance_variable_set(:@cancelled_at, parse_time(data[:cancelled_at]))
        deployment.instance_variable_set(:@cancellation_reason, data[:cancellation_reason])
        deployment.instance_variable_set(:@state_transitions, [])

        deployment
      end

      private

      def generate_id
        "deploy_#{SecureRandom.hex(8)}"
      end

      def validate!
        raise ValidationError, "organization_id is required" if organization_id.nil? || organization_id.empty?
        raise ValidationError, "unit_id is required" if unit_id.nil? || unit_id.empty?
        raise ValidationError, "guest_name is required" if guest_name.nil? || guest_name.empty?
        raise ValidationError, "move_in_date is required" if move_in_date.nil?
        raise ValidationError, "move_out_date is required" if move_out_date.nil?
        raise ValidationError, "move_out_date must be after move_in_date" if move_out_date <= move_in_date
      end

      def can_be_activated?
        # Can add additional guards here, e.g.:
        # - Unit must have a furnishing template assigned
        # - Pre-move-in inspection must be complete
        # For now, just ensure we're in pending state (handled by state machine)
        true
      end

      def record_activation(_old_state, _new_state)
        @activated_at = Time.now
        @updated_at = @activated_at
      end

      def record_recovery(_old_state, _new_state)
        @recovered_at = Time.now
        @updated_at = @recovered_at
      end

      def record_cancellation(_old_state, _new_state)
        @cancelled_at = Time.now
        @updated_at = @cancelled_at
      end

      def self.parse_date(value)
        return nil if value.nil?
        return value if value.is_a?(Date)

        Date.parse(value)
      end

      def self.parse_time(value)
        return nil if value.nil?
        return value if value.is_a?(Time)

        Time.parse(value)
      end
    end

    # Error raised when validation fails.
    class ValidationError < StandardError; end

    # Error raised when trying to modify an immutable attribute.
    class ImmutableAttributeError < StandardError; end
  end
end
