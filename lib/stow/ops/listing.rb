# frozen_string_literal: true

module Stow
  module Ops
    # Represents a listing created in the ops app on behalf of a customer.
    #
    # Listings can only be created when there is a qualifying customer action
    # recorded — enforced by ListingPolicy.
    class Listing
      attr_reader :id, :customer_id, :title, :description, :created_at, :customer_action

      # @param customer_id [String] the customer this listing belongs to
      # @param title [String] listing title
      # @param description [String] listing description
      # @param customer_action [CustomerAction] the qualifying customer action
      def initialize(customer_id:, title:, description: "", customer_action:)
        raise ArgumentError, "customer_id is required" if customer_id.nil? || customer_id.to_s.strip.empty?
        raise ArgumentError, "title is required" if title.nil? || title.to_s.strip.empty?
        raise ArgumentError, "customer_action is required" if customer_action.nil?

        @id = generate_id
        @customer_id = customer_id.to_s
        @title = title
        @description = description
        @customer_action = customer_action
        @created_at = Time.now
      end

      private

      def generate_id
        format("lst_%s", SecureRandom.hex(8))
      end
    end
  end
end
