# frozen_string_literal: true

module Stow
  module Ops
    # Represents an action taken by a customer that enables downstream
    # operations such as listing creation in the ops app.
    #
    # A customer action records what the customer did, when they did it,
    # and provides a reference for audit/policy purposes.
    class CustomerAction
      attr_reader :customer_id, :action_type, :performed_at, :metadata

      # @param customer_id [String] unique identifier for the customer
      # @param action_type [Symbol] the type of action performed (e.g. :request_listing, :approve_terms)
      # @param performed_at [Time] when the action was performed
      # @param metadata [Hash] additional context about the action
      def initialize(customer_id:, action_type:, performed_at: Time.now, metadata: {})
        raise ArgumentError, "customer_id is required" if customer_id.nil? || customer_id.to_s.strip.empty?
        raise ArgumentError, "action_type is required" if action_type.nil?

        @customer_id = customer_id.to_s
        @action_type = action_type.to_sym
        @performed_at = performed_at
        @metadata = metadata.freeze
      end

      # Whether this action qualifies as a prerequisite for listing creation.
      #
      # @return [Boolean]
      def enables_listing_creation?
        LISTING_ENABLING_ACTIONS.include?(@action_type)
      end

      # Action types that satisfy the prerequisite for creating a listing.
      LISTING_ENABLING_ACTIONS = %i[
        request_listing
        approve_terms
        submit_intake_form
      ].freeze
    end
  end
end
