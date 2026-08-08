# frozen_string_literal: true

module Stow
  module Ops
    # Policy that enforces the business rule: creating a listing in the ops app
    # requires a qualifying customer action.
    #
    # This ensures ops personnel cannot create listings without evidence that
    # the customer has initiated or approved the process.
    #
    # @example
    #   action = CustomerAction.new(customer_id: "cust_123", action_type: :request_listing)
    #   policy = ListingPolicy.new(customer_actions: [action])
    #
    #   if policy.can_create_listing?(customer_id: "cust_123")
    #     listing = policy.create_listing!(customer_id: "cust_123", title: "My Listing")
    #   end
    #
    class ListingPolicy
      # Error raised when attempting to create a listing without a qualifying
      # customer action.
      class CustomerActionRequired < StandardError
        def initialize(customer_id)
          super(
            "Cannot create listing for customer '#{customer_id}': " \
            "no qualifying customer action found. " \
            "A customer action (e.g. request_listing, approve_terms, submit_intake_form) " \
            "must be recorded before a listing can be created in the ops app."
          )
        end
      end

      # @param customer_actions [Array<CustomerAction>] known customer actions
      def initialize(customer_actions: [])
        @customer_actions = customer_actions
      end

      # Add a customer action to the policy's known actions.
      #
      # @param action [CustomerAction]
      # @return [self]
      def record_action(action)
        @customer_actions << action
        self
      end

      # Check whether a listing can be created for the given customer.
      #
      # @param customer_id [String] the customer to check
      # @return [Boolean] true if there is a qualifying action for this customer
      def can_create_listing?(customer_id:)
        qualifying_action_for(customer_id) != nil
      end

      # Create a listing, enforcing the customer action dependency.
      #
      # @param customer_id [String]
      # @param title [String]
      # @param description [String]
      # @return [Listing] the created listing
      # @raise [CustomerActionRequired] if no qualifying action exists
      def create_listing!(customer_id:, title:, description: "")
        action = qualifying_action_for(customer_id)
        raise CustomerActionRequired.new(customer_id) unless action

        Listing.new(
          customer_id: customer_id,
          title: title,
          description: description,
          customer_action: action
        )
      end

      private

      def qualifying_action_for(customer_id)
        @customer_actions.find do |action|
          action.customer_id == customer_id.to_s && action.enables_listing_creation?
        end
      end
    end
  end
end
