# frozen_string_literal: true

module Stow
  module Ops
    # Represents a listing created in the ops app on behalf of a customer.
    #
    # Listings can only be created when there is a qualifying customer action
    # recorded — enforced by ListingPolicy.
    #
    # Each listing has a VariantCollection for managing image variants
    # (e.g. original, medium, thumbnail) and downloading them as zips.
    class Listing
      attr_reader :id, :customer_id, :title, :description, :created_at,
                  :customer_action, :variants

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
        @variants = VariantCollection.new(listing_id: @id)
      end

      # Convenience: download a zip of a specific variant.
      #
      # @param variant_name [Symbol, String] which variant to zip
      # @param output_dir [String] where to write the zip
      # @return [String] path to the zip file
      def download_variant_zip(variant_name:, output_dir:)
        @variants.download_zip(name: variant_name, output_dir: output_dir)
      end

      # Convenience: download zips for all non-empty variants.
      #
      # @param output_dir [String] where to write the zip files
      # @return [Hash<Symbol, String>] map of variant name to zip path
      def download_all_variant_zips(output_dir:)
        @variants.download_all_zips(output_dir: output_dir)
      end

      private

      def generate_id
        format("lst_%s", SecureRandom.hex(8))
      end
    end
  end
end
