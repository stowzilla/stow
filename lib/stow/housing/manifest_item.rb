# frozen_string_literal: true

require "securerandom"

module Stow
  module Housing
    # Represents a single item within a DeploymentManifest.
    #
    # ManifestItem captures the expected items in a deployed unit at a point in time.
    # Items are copied from the FurnishingTemplate when the manifest is generated,
    # creating an immutable snapshot of what should be present.
    #
    # @example Creating a manifest item
    #   item = ManifestItem.new(
    #     name: "Queen Bed Frame",
    #     category: "bedroom",
    #     quantity: 1,
    #     sku: "BED-Q-001",
    #     notes: "Includes headboard"
    #   )
    #
    #   item.name      # => "Queen Bed Frame"
    #   item.quantity  # => 1
    #
    class ManifestItem
      attr_reader :id, :name, :category, :quantity
      attr_reader :sku, :barcode, :serial_number
      attr_reader :unit_cost, :notes, :metadata

      # Create a new manifest item.
      #
      # @param name [String] item name (required)
      # @param category [String, nil] item category (e.g., bedroom, kitchen, bathroom)
      # @param quantity [Integer] expected quantity (default: 1)
      # @param sku [String, nil] stock keeping unit code
      # @param barcode [String, nil] barcode identifier
      # @param serial_number [String, nil] unique serial number for high-value items
      # @param unit_cost [Numeric, nil] cost per unit (for tracking/reporting)
      # @param notes [String, nil] additional notes about the item
      # @param metadata [Hash, nil] custom metadata
      # @param id [String, nil] item ID (auto-generated if not provided)
      def initialize(
        name:,
        category: nil,
        quantity: 1,
        sku: nil,
        barcode: nil,
        serial_number: nil,
        unit_cost: nil,
        notes: nil,
        metadata: nil,
        id: nil
      )
        @id = id || generate_id
        @name = name
        @category = category
        @quantity = quantity
        @sku = sku
        @barcode = barcode
        @serial_number = serial_number
        @unit_cost = unit_cost
        @notes = notes
        @metadata = metadata || {}

        validate!
      end

      # Total cost for this item (quantity × unit_cost).
      #
      # @return [Numeric, nil] total cost, or nil if unit_cost not set
      def total_cost
        return nil unless unit_cost

        quantity * unit_cost
      end

      # Check if this is a serialized (individually tracked) item.
      #
      # @return [Boolean] true if item has a serial number
      def serialized?
        !serial_number.nil? && !serial_number.empty?
      end

      # Serialize to a hash for persistence.
      #
      # @return [Hash] the item as a hash
      def to_h
        {
          id: id,
          name: name,
          category: category,
          quantity: quantity,
          sku: sku,
          barcode: barcode,
          serial_number: serial_number,
          unit_cost: unit_cost,
          notes: notes,
          metadata: metadata
        }.compact
      end

      # Restore a manifest item from a hash.
      #
      # @param data [Hash] the serialized item data
      # @return [ManifestItem] a new ManifestItem instance
      def self.from_h(data)
        data = data.transform_keys(&:to_sym)

        new(
          id: data[:id],
          name: data[:name],
          category: data[:category],
          quantity: data[:quantity] || 1,
          sku: data[:sku],
          barcode: data[:barcode],
          serial_number: data[:serial_number],
          unit_cost: data[:unit_cost],
          notes: data[:notes],
          metadata: data[:metadata]
        )
      end

      # Compare items for equality.
      #
      # @param other [ManifestItem] item to compare
      # @return [Boolean] true if items have the same id
      def ==(other)
        return false unless other.is_a?(ManifestItem)

        id == other.id
      end

      alias eql? ==

      def hash
        id.hash
      end

      private

      def generate_id
        "item_#{SecureRandom.hex(8)}"
      end

      def validate!
        raise ValidationError, "name is required" if name.nil? || name.empty?
        raise ValidationError, "quantity must be positive" if quantity.nil? || quantity < 1
        raise ValidationError, "unit_cost cannot be negative" if unit_cost && unit_cost < 0
      end
    end
  end
end
