# frozen_string_literal: true

require "securerandom"
require "time"
require_relative "manifest_item"

module Stow
  module Housing
    # Represents a deployment manifest - a snapshot of expected items for a deployment.
    #
    # A DeploymentManifest captures what items should be present in a furnished unit
    # at the time of deployment. The manifest is typically generated from a
    # FurnishingTemplate when a deployment is created or activated.
    #
    # ## Purpose
    #
    # The manifest serves as the authoritative record of expected inventory:
    # - Pre-move-in: Verifies unit is properly furnished before guest arrival
    # - Post-move-out: Used for reconciliation during recovery inspection
    # - Dispute resolution: Provides evidence of what was present at deployment time
    #
    # ## Generation
    #
    # Manifests can be generated from a furnishing template or created manually:
    #
    # ```ruby
    # # From a template (typical flow)
    # manifest = DeploymentManifest.generate_from_template(
    #   deployment: deployment,
    #   template_items: [
    #     { name: "Queen Bed", category: "bedroom", quantity: 1 },
    #     { name: "Bath Towel", category: "bathroom", quantity: 4 }
    #   ]
    # )
    #
    # # Manual creation
    # manifest = DeploymentManifest.new(
    #   deployment_id: "deploy_abc123",
    #   organization_id: "org_acme",
    #   items: [ManifestItem.new(name: "Sofa", quantity: 1)]
    # )
    # ```
    #
    # ## Immutability
    #
    # Once generated, manifest items should not be modified - the manifest represents
    # a point-in-time snapshot. If the furnishing template changes, a new manifest
    # version can be generated using `regenerate`.
    #
    # @example Basic usage
    #   manifest = DeploymentManifest.new(
    #     deployment_id: "deploy_abc123",
    #     organization_id: "org_acme"
    #   )
    #
    #   manifest.add_item(name: "Queen Bed", category: "bedroom")
    #   manifest.add_item(name: "Nightstand", category: "bedroom", quantity: 2)
    #
    #   manifest.item_count    # => 3 (total quantity)
    #   manifest.unique_items  # => 2 (distinct items)
    #   manifest.finalize!
    #
    class DeploymentManifest
      attr_reader :id, :deployment_id, :organization_id
      attr_reader :template_id, :template_version
      attr_reader :items, :version
      attr_reader :notes, :metadata
      attr_reader :created_at, :updated_at, :finalized_at

      # Create a new deployment manifest.
      #
      # @param deployment_id [String] the associated deployment ID (required)
      # @param organization_id [String] the owning organization ID (required)
      # @param template_id [String, nil] the source furnishing template ID
      # @param template_version [Integer, nil] the template version used
      # @param items [Array<ManifestItem>, nil] initial items
      # @param version [Integer] manifest version (default: 1)
      # @param notes [String, nil] optional notes
      # @param metadata [Hash, nil] custom metadata
      # @param id [String, nil] manifest ID (auto-generated if not provided)
      def initialize(
        deployment_id:,
        organization_id:,
        template_id: nil,
        template_version: nil,
        items: nil,
        version: 1,
        notes: nil,
        metadata: nil,
        id: nil
      )
        @id = id || generate_id
        @deployment_id = deployment_id
        @organization_id = organization_id
        @template_id = template_id
        @template_version = template_version
        @items = items || []
        @version = version
        @notes = notes
        @metadata = metadata || {}
        @created_at = Time.now
        @updated_at = @created_at
        @finalized_at = nil

        validate!
      end

      # Generate a manifest from template items.
      #
      # This is the primary factory method for creating manifests. It takes
      # a deployment and an array of template item data, creating proper
      # ManifestItem instances for each.
      #
      # @param deployment [Deployment] the deployment to generate for
      # @param template_items [Array<Hash>] array of item attributes
      # @param template_id [String, nil] optional template identifier
      # @param template_version [Integer, nil] optional template version
      # @param notes [String, nil] optional notes
      # @param metadata [Hash, nil] optional metadata
      # @return [DeploymentManifest] the generated manifest
      def self.generate_from_template(
        deployment:,
        template_items:,
        template_id: nil,
        template_version: nil,
        notes: nil,
        metadata: nil
      )
        items = template_items.map do |item_data|
          ManifestItem.from_h(item_data)
        end

        new(
          deployment_id: deployment.id,
          organization_id: deployment.organization_id,
          template_id: template_id,
          template_version: template_version,
          items: items,
          notes: notes,
          metadata: metadata
        )
      end

      # Add an item to the manifest.
      #
      # @param name [String] item name
      # @param category [String, nil] item category
      # @param quantity [Integer] quantity (default: 1)
      # @param kwargs [Hash] additional ManifestItem attributes
      # @return [ManifestItem] the added item
      # @raise [ImmutableManifestError] if manifest is finalized
      def add_item(name:, category: nil, quantity: 1, **kwargs)
        raise ImmutableManifestError, "Cannot modify finalized manifest" if finalized?

        item = ManifestItem.new(
          name: name,
          category: category,
          quantity: quantity,
          **kwargs
        )
        @items << item
        touch
        item
      end

      # Remove an item from the manifest by ID.
      #
      # @param item_id [String] the item ID to remove
      # @return [ManifestItem, nil] the removed item, or nil if not found
      # @raise [ImmutableManifestError] if manifest is finalized
      def remove_item(item_id)
        raise ImmutableManifestError, "Cannot modify finalized manifest" if finalized?

        item = @items.find { |i| i.id == item_id }
        return nil unless item

        @items.delete(item)
        touch
        item
      end

      # Find an item by ID.
      #
      # @param item_id [String] the item ID to find
      # @return [ManifestItem, nil] the found item, or nil
      def find_item(item_id)
        @items.find { |i| i.id == item_id }
      end

      # Find items by category.
      #
      # @param category [String] the category to filter by
      # @return [Array<ManifestItem>] items in the category
      def items_by_category(category)
        @items.select { |i| i.category == category }
      end

      # Get all unique categories in the manifest.
      #
      # @return [Array<String>] sorted list of categories
      def categories
        @items.map(&:category).compact.uniq.sort
      end

      # Total count of items (sum of quantities).
      #
      # @return [Integer] total item count
      def item_count
        @items.sum(&:quantity)
      end

      # Count of unique items (distinct ManifestItems).
      #
      # @return [Integer] unique item count
      def unique_items
        @items.size
      end

      # Total value of all items.
      #
      # @return [Numeric, nil] total cost, or nil if any item lacks cost
      def total_value
        return nil if @items.any? { |i| i.unit_cost.nil? }

        @items.sum(&:total_cost)
      end

      # Check if the manifest is empty.
      #
      # @return [Boolean] true if no items
      def empty?
        @items.empty?
      end

      # Finalize the manifest, preventing further modifications.
      #
      # @return [self]
      def finalize!
        @finalized_at = Time.now
        @updated_at = @finalized_at
        self
      end

      # Check if the manifest is finalized.
      #
      # @return [Boolean] true if finalized
      def finalized?
        !@finalized_at.nil?
      end

      # Create a new version of this manifest (for regeneration).
      #
      # @param template_items [Array<Hash>] new template items
      # @param template_version [Integer, nil] new template version
      # @return [DeploymentManifest] the new manifest version
      def regenerate(template_items:, template_version: nil)
        items = template_items.map do |item_data|
          ManifestItem.from_h(item_data)
        end

        self.class.new(
          deployment_id: deployment_id,
          organization_id: organization_id,
          template_id: template_id,
          template_version: template_version || @template_version,
          items: items,
          version: @version + 1,
          notes: notes,
          metadata: metadata
        )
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
        "MANIFEST##{deployment_id}#v#{version}"
      end

      # Serialize to a hash for persistence.
      #
      # @return [Hash] the manifest as a hash
      def to_h
        {
          id: id,
          deployment_id: deployment_id,
          organization_id: organization_id,
          template_id: template_id,
          template_version: template_version,
          items: @items.map(&:to_h),
          version: version,
          notes: notes,
          metadata: metadata,
          created_at: created_at&.iso8601,
          updated_at: updated_at&.iso8601,
          finalized_at: finalized_at&.iso8601
        }.compact
      end

      # Restore a manifest from a hash.
      #
      # @param data [Hash] the serialized manifest data
      # @return [DeploymentManifest] a new DeploymentManifest instance
      def self.from_h(data)
        data = data.transform_keys(&:to_sym)

        items = (data[:items] || []).map { |item_data| ManifestItem.from_h(item_data) }

        manifest = allocate
        manifest.instance_variable_set(:@id, data[:id])
        manifest.instance_variable_set(:@deployment_id, data[:deployment_id])
        manifest.instance_variable_set(:@organization_id, data[:organization_id])
        manifest.instance_variable_set(:@template_id, data[:template_id])
        manifest.instance_variable_set(:@template_version, data[:template_version])
        manifest.instance_variable_set(:@items, items)
        manifest.instance_variable_set(:@version, data[:version] || 1)
        manifest.instance_variable_set(:@notes, data[:notes])
        manifest.instance_variable_set(:@metadata, data[:metadata] || {})
        manifest.instance_variable_set(:@created_at, parse_time(data[:created_at]))
        manifest.instance_variable_set(:@updated_at, parse_time(data[:updated_at]))
        manifest.instance_variable_set(:@finalized_at, parse_time(data[:finalized_at]))

        manifest
      end

      # Generate a summary of items grouped by category.
      #
      # @return [Hash<String, Array<Hash>>] items grouped by category
      def summary_by_category
        grouped = @items.group_by { |i| i.category || "uncategorized" }
        grouped.transform_values do |items|
          items.map { |i| { name: i.name, quantity: i.quantity } }
        end
      end

      private

      def generate_id
        "manifest_#{SecureRandom.hex(8)}"
      end

      def validate!
        raise ValidationError, "deployment_id is required" if deployment_id.nil? || deployment_id.empty?
        raise ValidationError, "organization_id is required" if organization_id.nil? || organization_id.empty?
        raise ValidationError, "version must be positive" if version.nil? || version < 1
      end

      def touch
        @updated_at = Time.now
      end

      def self.parse_time(value)
        return nil if value.nil?
        return value if value.is_a?(Time)

        Time.parse(value)
      end
    end

    # Error raised when attempting to modify a finalized manifest.
    class ImmutableManifestError < StandardError; end
  end
end
