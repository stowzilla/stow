# frozen_string_literal: true

require "minitest/autorun"
require_relative "../../../lib/stow"

class ManifestItemTest < Minitest::Test
  # ============================================
  # Initialization Tests
  # ============================================

  def test_creates_item_with_required_attributes
    item = Stow::Housing::ManifestItem.new(name: "Queen Bed")

    assert_equal "Queen Bed", item.name
    assert_equal 1, item.quantity
    assert item.id.start_with?("item_")
  end

  def test_creates_item_with_all_attributes
    item = Stow::Housing::ManifestItem.new(
      name: "Queen Bed Frame",
      category: "bedroom",
      quantity: 2,
      sku: "BED-Q-001",
      barcode: "123456789",
      serial_number: "SN-001",
      unit_cost: 299.99,
      notes: "Includes headboard",
      metadata: { color: "walnut" }
    )

    assert_equal "Queen Bed Frame", item.name
    assert_equal "bedroom", item.category
    assert_equal 2, item.quantity
    assert_equal "BED-Q-001", item.sku
    assert_equal "123456789", item.barcode
    assert_equal "SN-001", item.serial_number
    assert_equal 299.99, item.unit_cost
    assert_equal "Includes headboard", item.notes
    assert_equal({ color: "walnut" }, item.metadata)
  end

  def test_accepts_custom_id
    item = Stow::Housing::ManifestItem.new(name: "Sofa", id: "item_custom123")
    assert_equal "item_custom123", item.id
  end

  def test_generates_unique_id_if_not_provided
    item1 = Stow::Housing::ManifestItem.new(name: "Chair")
    item2 = Stow::Housing::ManifestItem.new(name: "Chair")

    refute_equal item1.id, item2.id
  end

  # ============================================
  # Validation Tests
  # ============================================

  def test_requires_name
    error = assert_raises(Stow::Housing::ValidationError) do
      Stow::Housing::ManifestItem.new(name: nil)
    end
    assert_equal "name is required", error.message

    error = assert_raises(Stow::Housing::ValidationError) do
      Stow::Housing::ManifestItem.new(name: "")
    end
    assert_equal "name is required", error.message
  end

  def test_requires_positive_quantity
    error = assert_raises(Stow::Housing::ValidationError) do
      Stow::Housing::ManifestItem.new(name: "Chair", quantity: 0)
    end
    assert_equal "quantity must be positive", error.message

    error = assert_raises(Stow::Housing::ValidationError) do
      Stow::Housing::ManifestItem.new(name: "Chair", quantity: -1)
    end
    assert_equal "quantity must be positive", error.message
  end

  def test_requires_non_negative_unit_cost
    error = assert_raises(Stow::Housing::ValidationError) do
      Stow::Housing::ManifestItem.new(name: "Chair", unit_cost: -10)
    end
    assert_equal "unit_cost cannot be negative", error.message
  end

  def test_allows_nil_unit_cost
    item = Stow::Housing::ManifestItem.new(name: "Chair", unit_cost: nil)
    assert_nil item.unit_cost
  end

  def test_allows_zero_unit_cost
    item = Stow::Housing::ManifestItem.new(name: "Chair", unit_cost: 0)
    assert_equal 0, item.unit_cost
  end

  # ============================================
  # Total Cost Tests
  # ============================================

  def test_total_cost_returns_nil_when_unit_cost_nil
    item = Stow::Housing::ManifestItem.new(name: "Chair", quantity: 2)
    assert_nil item.total_cost
  end

  def test_total_cost_calculates_from_quantity_and_unit_cost
    item = Stow::Housing::ManifestItem.new(name: "Chair", quantity: 3, unit_cost: 50.00)
    assert_equal 150.00, item.total_cost
  end

  def test_total_cost_handles_single_quantity
    item = Stow::Housing::ManifestItem.new(name: "Sofa", quantity: 1, unit_cost: 899.99)
    assert_equal 899.99, item.total_cost
  end

  # ============================================
  # Serialized Tests
  # ============================================

  def test_serialized_returns_true_when_serial_number_present
    item = Stow::Housing::ManifestItem.new(name: "TV", serial_number: "SN-12345")
    assert item.serialized?
  end

  def test_serialized_returns_false_when_serial_number_nil
    item = Stow::Housing::ManifestItem.new(name: "Towel")
    refute item.serialized?
  end

  def test_serialized_returns_false_when_serial_number_empty
    item = Stow::Housing::ManifestItem.new(name: "Towel", serial_number: "")
    refute item.serialized?
  end

  # ============================================
  # Serialization Tests
  # ============================================

  def test_to_h_serializes_all_attributes
    item = Stow::Housing::ManifestItem.new(
      id: "item_abc",
      name: "Queen Bed",
      category: "bedroom",
      quantity: 1,
      sku: "BED-001",
      barcode: "123456",
      serial_number: "SN-001",
      unit_cost: 299.99,
      notes: "Test notes",
      metadata: { color: "brown" }
    )

    hash = item.to_h

    assert_equal "item_abc", hash[:id]
    assert_equal "Queen Bed", hash[:name]
    assert_equal "bedroom", hash[:category]
    assert_equal 1, hash[:quantity]
    assert_equal "BED-001", hash[:sku]
    assert_equal "123456", hash[:barcode]
    assert_equal "SN-001", hash[:serial_number]
    assert_equal 299.99, hash[:unit_cost]
    assert_equal "Test notes", hash[:notes]
    assert_equal({ color: "brown" }, hash[:metadata])
  end

  def test_to_h_omits_nil_values
    item = Stow::Housing::ManifestItem.new(name: "Chair")
    hash = item.to_h

    refute hash.key?(:category)
    refute hash.key?(:sku)
    refute hash.key?(:notes)
  end

  def test_from_h_restores_item
    original = Stow::Housing::ManifestItem.new(
      name: "Queen Bed",
      category: "bedroom",
      quantity: 2,
      sku: "BED-001",
      unit_cost: 299.99,
      notes: "Includes headboard",
      metadata: { color: "walnut" }
    )

    restored = Stow::Housing::ManifestItem.from_h(original.to_h)

    assert_equal original.id, restored.id
    assert_equal original.name, restored.name
    assert_equal original.category, restored.category
    assert_equal original.quantity, restored.quantity
    assert_equal original.sku, restored.sku
    assert_equal original.unit_cost, restored.unit_cost
    assert_equal original.notes, restored.notes
    assert_equal original.metadata, restored.metadata
  end

  def test_from_h_handles_string_keys
    hash = {
      "name" => "Chair",
      "category" => "living_room",
      "quantity" => 4
    }

    item = Stow::Housing::ManifestItem.from_h(hash)

    assert_equal "Chair", item.name
    assert_equal "living_room", item.category
    assert_equal 4, item.quantity
  end

  def test_from_h_defaults_quantity_to_1
    hash = { name: "Lamp" }
    item = Stow::Housing::ManifestItem.from_h(hash)

    assert_equal 1, item.quantity
  end

  # ============================================
  # Equality Tests
  # ============================================

  def test_items_with_same_id_are_equal
    item1 = Stow::Housing::ManifestItem.new(name: "Chair", id: "item_123")
    item2 = Stow::Housing::ManifestItem.new(name: "Different Name", id: "item_123")

    assert_equal item1, item2
    assert item1.eql?(item2)
  end

  def test_items_with_different_ids_are_not_equal
    item1 = Stow::Housing::ManifestItem.new(name: "Chair", id: "item_123")
    item2 = Stow::Housing::ManifestItem.new(name: "Chair", id: "item_456")

    refute_equal item1, item2
  end

  def test_non_manifest_item_comparisons_return_false
    item = Stow::Housing::ManifestItem.new(name: "Chair")
    refute_equal item, "not an item"
  end

  def test_equal_items_have_consistent_hash_codes
    item1 = Stow::Housing::ManifestItem.new(name: "Chair", id: "item_123")
    item2 = Stow::Housing::ManifestItem.new(name: "Different", id: "item_123")

    assert_equal item1.hash, item2.hash
  end
end
