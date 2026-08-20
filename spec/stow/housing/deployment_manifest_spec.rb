# frozen_string_literal: true

require "minitest/autorun"
require "date"
require_relative "../../../lib/stow"

class DeploymentManifestTest < Minitest::Test
  def setup
    @deployment = Stow::Housing::Deployment.new(
      organization_id: "org_acme",
      unit_id: "unit_101",
      guest_name: "Alice Smith",
      move_in_date: Date.new(2026, 9, 1),
      move_out_date: Date.new(2026, 9, 30)
    )

    @template_items = [
      { name: "Queen Bed", category: "bedroom", quantity: 1, sku: "BED-Q-001" },
      { name: "Nightstand", category: "bedroom", quantity: 2 },
      { name: "Bath Towel", category: "bathroom", quantity: 4 },
      { name: "Sofa", category: "living_room", quantity: 1, unit_cost: 599.99 }
    ]
  end

  # ============================================
  # Initialization Tests
  # ============================================

  def test_creates_manifest_with_required_attributes
    manifest = Stow::Housing::DeploymentManifest.new(
      deployment_id: "deploy_abc",
      organization_id: "org_acme"
    )

    assert_equal "deploy_abc", manifest.deployment_id
    assert_equal "org_acme", manifest.organization_id
    assert manifest.id.start_with?("manifest_")
    assert_equal 1, manifest.version
    assert_equal [], manifest.items
    assert_instance_of Time, manifest.created_at
  end

  def test_accepts_optional_attributes
    manifest = Stow::Housing::DeploymentManifest.new(
      deployment_id: "deploy_abc",
      organization_id: "org_acme",
      template_id: "template_1br",
      template_version: 3,
      version: 2,
      notes: "Initial setup",
      metadata: { source: "api" }
    )

    assert_equal "template_1br", manifest.template_id
    assert_equal 3, manifest.template_version
    assert_equal 2, manifest.version
    assert_equal "Initial setup", manifest.notes
    assert_equal({ source: "api" }, manifest.metadata)
  end

  def test_requires_deployment_id
    error = assert_raises(Stow::Housing::ValidationError) do
      Stow::Housing::DeploymentManifest.new(deployment_id: nil, organization_id: "org")
    end
    assert_equal "deployment_id is required", error.message

    error = assert_raises(Stow::Housing::ValidationError) do
      Stow::Housing::DeploymentManifest.new(deployment_id: "", organization_id: "org")
    end
    assert_equal "deployment_id is required", error.message
  end

  def test_requires_organization_id
    error = assert_raises(Stow::Housing::ValidationError) do
      Stow::Housing::DeploymentManifest.new(deployment_id: "deploy_abc", organization_id: nil)
    end
    assert_equal "organization_id is required", error.message

    error = assert_raises(Stow::Housing::ValidationError) do
      Stow::Housing::DeploymentManifest.new(deployment_id: "deploy_abc", organization_id: "")
    end
    assert_equal "organization_id is required", error.message
  end

  def test_requires_positive_version
    error = assert_raises(Stow::Housing::ValidationError) do
      Stow::Housing::DeploymentManifest.new(deployment_id: "deploy_abc", organization_id: "org", version: 0)
    end
    assert_equal "version must be positive", error.message
  end

  # ============================================
  # Generate from Template Tests
  # ============================================

  def test_generate_from_template_creates_manifest
    manifest = Stow::Housing::DeploymentManifest.generate_from_template(
      deployment: @deployment,
      template_items: @template_items
    )

    assert_equal @deployment.id, manifest.deployment_id
    assert_equal @deployment.organization_id, manifest.organization_id
    assert_equal 4, manifest.unique_items
    assert_equal 8, manifest.item_count # 1 + 2 + 4 + 1
  end

  def test_generate_from_template_includes_template_metadata
    manifest = Stow::Housing::DeploymentManifest.generate_from_template(
      deployment: @deployment,
      template_items: @template_items,
      template_id: "template_standard_1br",
      template_version: 5
    )

    assert_equal "template_standard_1br", manifest.template_id
    assert_equal 5, manifest.template_version
  end

  def test_generate_from_template_copies_item_attributes
    manifest = Stow::Housing::DeploymentManifest.generate_from_template(
      deployment: @deployment,
      template_items: @template_items
    )

    bed = manifest.items.find { |i| i.name == "Queen Bed" }
    assert_equal "bedroom", bed.category
    assert_equal 1, bed.quantity
    assert_equal "BED-Q-001", bed.sku

    towels = manifest.items.find { |i| i.name == "Bath Towel" }
    assert_equal 4, towels.quantity
  end

  def test_generate_from_template_accepts_notes_and_metadata
    manifest = Stow::Housing::DeploymentManifest.generate_from_template(
      deployment: @deployment,
      template_items: @template_items,
      notes: "VIP guest setup",
      metadata: { priority: "high" }
    )

    assert_equal "VIP guest setup", manifest.notes
    assert_equal({ priority: "high" }, manifest.metadata)
  end

  # ============================================
  # Add Item Tests
  # ============================================

  def test_add_item_adds_to_manifest
    manifest = Stow::Housing::DeploymentManifest.new(
      deployment_id: "deploy_abc",
      organization_id: "org_acme"
    )

    item = manifest.add_item(name: "Desk Chair", category: "office")

    assert_equal 1, manifest.unique_items
    assert_equal "Desk Chair", item.name
    assert_equal "office", item.category
  end

  def test_add_item_returns_item
    manifest = Stow::Housing::DeploymentManifest.new(
      deployment_id: "deploy_abc",
      organization_id: "org_acme"
    )

    item = manifest.add_item(name: "Lamp", quantity: 2)

    assert_instance_of Stow::Housing::ManifestItem, item
    assert_equal 2, item.quantity
  end

  def test_add_item_updates_timestamp
    manifest = Stow::Housing::DeploymentManifest.new(
      deployment_id: "deploy_abc",
      organization_id: "org_acme"
    )
    original_time = manifest.updated_at
    sleep 0.01
    manifest.add_item(name: "Chair")

    assert_operator manifest.updated_at, :>, original_time
  end

  def test_add_item_supports_additional_attributes
    manifest = Stow::Housing::DeploymentManifest.new(
      deployment_id: "deploy_abc",
      organization_id: "org_acme"
    )

    item = manifest.add_item(
      name: "TV",
      category: "living_room",
      sku: "TV-55",
      serial_number: "SN-12345",
      unit_cost: 499.99
    )

    assert_equal "TV-55", item.sku
    assert_equal "SN-12345", item.serial_number
    assert_equal 499.99, item.unit_cost
  end

  def test_add_item_raises_when_finalized
    manifest = Stow::Housing::DeploymentManifest.new(
      deployment_id: "deploy_abc",
      organization_id: "org_acme"
    )
    manifest.finalize!

    error = assert_raises(Stow::Housing::ImmutableManifestError) do
      manifest.add_item(name: "Chair")
    end
    assert_equal "Cannot modify finalized manifest", error.message
  end

  # ============================================
  # Remove Item Tests
  # ============================================

  def test_remove_item_removes_by_id
    manifest = Stow::Housing::DeploymentManifest.new(
      deployment_id: "deploy_abc",
      organization_id: "org_acme"
    )
    manifest.add_item(name: "Chair")
    manifest.add_item(name: "Table")

    item = manifest.items.first
    removed = manifest.remove_item(item.id)

    assert_equal item, removed
    assert_equal 1, manifest.unique_items
  end

  def test_remove_item_returns_nil_for_unknown_id
    manifest = Stow::Housing::DeploymentManifest.new(
      deployment_id: "deploy_abc",
      organization_id: "org_acme"
    )
    manifest.add_item(name: "Chair")

    result = manifest.remove_item("nonexistent_id")
    assert_nil result
  end

  def test_remove_item_raises_when_finalized
    manifest = Stow::Housing::DeploymentManifest.new(
      deployment_id: "deploy_abc",
      organization_id: "org_acme"
    )
    manifest.add_item(name: "Chair")
    manifest.finalize!

    assert_raises(Stow::Housing::ImmutableManifestError) do
      manifest.remove_item(manifest.items.first.id)
    end
  end

  # ============================================
  # Find Item Tests
  # ============================================

  def test_find_item_by_id
    manifest = Stow::Housing::DeploymentManifest.generate_from_template(
      deployment: @deployment,
      template_items: @template_items
    )

    first_item = manifest.items.first
    found = manifest.find_item(first_item.id)

    assert_equal first_item, found
  end

  def test_find_item_returns_nil_for_unknown
    manifest = Stow::Housing::DeploymentManifest.generate_from_template(
      deployment: @deployment,
      template_items: @template_items
    )

    assert_nil manifest.find_item("unknown")
  end

  # ============================================
  # Items by Category Tests
  # ============================================

  def test_items_by_category
    manifest = Stow::Housing::DeploymentManifest.generate_from_template(
      deployment: @deployment,
      template_items: @template_items
    )

    bedroom_items = manifest.items_by_category("bedroom")

    assert_equal 2, bedroom_items.size
    assert_includes bedroom_items.map(&:name), "Queen Bed"
    assert_includes bedroom_items.map(&:name), "Nightstand"
  end

  def test_items_by_category_returns_empty_for_unknown
    manifest = Stow::Housing::DeploymentManifest.generate_from_template(
      deployment: @deployment,
      template_items: @template_items
    )

    assert_equal [], manifest.items_by_category("kitchen")
  end

  # ============================================
  # Categories Tests
  # ============================================

  def test_categories_returns_sorted_unique_list
    manifest = Stow::Housing::DeploymentManifest.generate_from_template(
      deployment: @deployment,
      template_items: @template_items
    )

    assert_equal ["bathroom", "bedroom", "living_room"], manifest.categories
  end

  def test_categories_excludes_nil
    manifest = Stow::Housing::DeploymentManifest.generate_from_template(
      deployment: @deployment,
      template_items: @template_items
    )
    manifest.add_item(name: "Uncategorized Item")

    refute_includes manifest.categories, nil
  end

  # ============================================
  # Count Tests
  # ============================================

  def test_item_count_returns_sum_of_quantities
    manifest = Stow::Housing::DeploymentManifest.generate_from_template(
      deployment: @deployment,
      template_items: @template_items
    )

    # 1 bed + 2 nightstands + 4 towels + 1 sofa = 8
    assert_equal 8, manifest.item_count
  end

  def test_item_count_returns_0_for_empty_manifest
    manifest = Stow::Housing::DeploymentManifest.new(
      deployment_id: "deploy_abc",
      organization_id: "org_acme"
    )

    assert_equal 0, manifest.item_count
  end

  def test_unique_items_returns_distinct_count
    manifest = Stow::Housing::DeploymentManifest.generate_from_template(
      deployment: @deployment,
      template_items: @template_items
    )

    assert_equal 4, manifest.unique_items
  end

  # ============================================
  # Total Value Tests
  # ============================================

  def test_total_value_returns_nil_if_any_item_lacks_cost
    manifest = Stow::Housing::DeploymentManifest.generate_from_template(
      deployment: @deployment,
      template_items: @template_items
    )

    assert_nil manifest.total_value
  end

  def test_total_value_calculates_when_all_items_have_cost
    items_with_cost = [
      { name: "Chair", quantity: 2, unit_cost: 100 },
      { name: "Table", quantity: 1, unit_cost: 250 },
      { name: "Lamp", quantity: 3, unit_cost: 50 }
    ]

    manifest = Stow::Housing::DeploymentManifest.generate_from_template(
      deployment: @deployment,
      template_items: items_with_cost
    )

    # (2 * 100) + (1 * 250) + (3 * 50) = 200 + 250 + 150 = 600
    assert_equal 600, manifest.total_value
  end

  # ============================================
  # Empty Tests
  # ============================================

  def test_empty_returns_true_for_no_items
    manifest = Stow::Housing::DeploymentManifest.new(
      deployment_id: "deploy_abc",
      organization_id: "org_acme"
    )

    assert manifest.empty?
  end

  def test_empty_returns_false_when_items_present
    manifest = Stow::Housing::DeploymentManifest.generate_from_template(
      deployment: @deployment,
      template_items: @template_items
    )

    refute manifest.empty?
  end

  # ============================================
  # Finalize Tests
  # ============================================

  def test_finalize_sets_timestamp
    manifest = Stow::Housing::DeploymentManifest.new(
      deployment_id: "deploy_abc",
      organization_id: "org_acme"
    )
    assert_nil manifest.finalized_at

    manifest.finalize!

    assert_instance_of Time, manifest.finalized_at
  end

  def test_finalize_updates_updated_at
    manifest = Stow::Housing::DeploymentManifest.new(
      deployment_id: "deploy_abc",
      organization_id: "org_acme"
    )
    original = manifest.updated_at
    sleep 0.01
    manifest.finalize!

    assert_operator manifest.updated_at, :>=, original
  end

  def test_finalize_returns_self
    manifest = Stow::Housing::DeploymentManifest.new(
      deployment_id: "deploy_abc",
      organization_id: "org_acme"
    )

    assert_equal manifest, manifest.finalize!
  end

  def test_finalized_returns_false_before_finalization
    manifest = Stow::Housing::DeploymentManifest.new(
      deployment_id: "deploy_abc",
      organization_id: "org_acme"
    )

    refute manifest.finalized?
  end

  def test_finalized_returns_true_after_finalization
    manifest = Stow::Housing::DeploymentManifest.new(
      deployment_id: "deploy_abc",
      organization_id: "org_acme"
    )
    manifest.finalize!

    assert manifest.finalized?
  end

  # ============================================
  # Regenerate Tests
  # ============================================

  def test_regenerate_creates_new_manifest_with_incremented_version
    original = Stow::Housing::DeploymentManifest.generate_from_template(
      deployment: @deployment,
      template_items: @template_items,
      template_id: "template_1br",
      template_version: 1,
      notes: "Original notes"
    )

    new_items = [
      { name: "King Bed", category: "bedroom", quantity: 1 },
      { name: "Armchair", category: "living_room", quantity: 2 }
    ]

    new_manifest = original.regenerate(template_items: new_items)

    assert_equal 2, new_manifest.version
    assert_equal original.deployment_id, new_manifest.deployment_id
    assert_equal original.organization_id, new_manifest.organization_id
  end

  def test_regenerate_replaces_items
    original = Stow::Housing::DeploymentManifest.generate_from_template(
      deployment: @deployment,
      template_items: @template_items
    )

    new_items = [
      { name: "King Bed", category: "bedroom", quantity: 1 }
    ]

    new_manifest = original.regenerate(template_items: new_items)

    assert_equal 1, new_manifest.unique_items
    assert_equal "King Bed", new_manifest.items.first.name
  end

  def test_regenerate_preserves_template_id_and_updates_version
    original = Stow::Housing::DeploymentManifest.generate_from_template(
      deployment: @deployment,
      template_items: @template_items,
      template_id: "template_1br",
      template_version: 1
    )

    new_manifest = original.regenerate(
      template_items: [{ name: "Chair" }],
      template_version: 2
    )

    assert_equal "template_1br", new_manifest.template_id
    assert_equal 2, new_manifest.template_version
  end

  def test_regenerate_generates_new_id
    original = Stow::Housing::DeploymentManifest.generate_from_template(
      deployment: @deployment,
      template_items: @template_items
    )

    new_manifest = original.regenerate(template_items: [{ name: "Chair" }])

    refute_equal original.id, new_manifest.id
  end

  # ============================================
  # DynamoDB Keys Tests
  # ============================================

  def test_partition_key
    manifest = Stow::Housing::DeploymentManifest.new(
      deployment_id: "deploy_abc123",
      organization_id: "org_acme",
      version: 2
    )

    assert_equal "ORG#org_acme", manifest.partition_key
  end

  def test_sort_key
    manifest = Stow::Housing::DeploymentManifest.new(
      deployment_id: "deploy_abc123",
      organization_id: "org_acme",
      version: 2
    )

    assert_equal "MANIFEST#deploy_abc123#v2", manifest.sort_key
  end

  # ============================================
  # Serialization Tests
  # ============================================

  def test_to_h_serializes_all_attributes
    manifest = Stow::Housing::DeploymentManifest.generate_from_template(
      deployment: @deployment,
      template_items: @template_items,
      template_id: "template_1br",
      template_version: 3,
      notes: "Test notes",
      metadata: { priority: "high" }
    )
    manifest.finalize!

    hash = manifest.to_h

    assert_equal manifest.id, hash[:id]
    assert_equal manifest.deployment_id, hash[:deployment_id]
    assert_equal manifest.organization_id, hash[:organization_id]
    assert_equal "template_1br", hash[:template_id]
    assert_equal 3, hash[:template_version]
    assert_equal 1, hash[:version]
    assert_equal "Test notes", hash[:notes]
    assert_equal({ priority: "high" }, hash[:metadata])
    assert_instance_of Array, hash[:items]
    assert_equal 4, hash[:items].size
    assert_instance_of String, hash[:created_at]
    assert_instance_of String, hash[:finalized_at]
  end

  def test_to_h_serializes_items
    manifest = Stow::Housing::DeploymentManifest.generate_from_template(
      deployment: @deployment,
      template_items: @template_items
    )

    hash = manifest.to_h
    bed_hash = hash[:items].find { |i| i[:name] == "Queen Bed" }

    assert_equal "bedroom", bed_hash[:category]
    assert_equal 1, bed_hash[:quantity]
    assert_equal "BED-Q-001", bed_hash[:sku]
  end

  def test_from_h_restores_manifest
    manifest = Stow::Housing::DeploymentManifest.generate_from_template(
      deployment: @deployment,
      template_items: @template_items,
      template_id: "template_1br",
      template_version: 3,
      notes: "Test notes"
    )
    manifest.finalize!

    restored = Stow::Housing::DeploymentManifest.from_h(manifest.to_h)

    assert_equal manifest.id, restored.id
    assert_equal manifest.deployment_id, restored.deployment_id
    assert_equal manifest.organization_id, restored.organization_id
    assert_equal manifest.template_id, restored.template_id
    assert_equal manifest.template_version, restored.template_version
    assert_equal manifest.version, restored.version
    assert_equal manifest.notes, restored.notes
    assert_equal manifest.unique_items, restored.unique_items
    assert restored.finalized?
  end

  def test_from_h_restores_items
    manifest = Stow::Housing::DeploymentManifest.generate_from_template(
      deployment: @deployment,
      template_items: @template_items
    )

    restored = Stow::Housing::DeploymentManifest.from_h(manifest.to_h)

    bed = restored.items.find { |i| i.name == "Queen Bed" }
    assert_equal "bedroom", bed.category
    assert_equal "BED-Q-001", bed.sku
  end

  def test_from_h_handles_string_keys
    manifest = Stow::Housing::DeploymentManifest.generate_from_template(
      deployment: @deployment,
      template_items: @template_items
    )

    hash = manifest.to_h.transform_keys(&:to_s)
    hash["items"] = hash["items"].map { |i| i.transform_keys(&:to_s) }

    restored = Stow::Housing::DeploymentManifest.from_h(hash)

    assert_equal manifest.id, restored.id
    assert_equal 4, restored.unique_items
  end

  # ============================================
  # Summary Tests
  # ============================================

  def test_summary_by_category_groups_items
    manifest = Stow::Housing::DeploymentManifest.generate_from_template(
      deployment: @deployment,
      template_items: @template_items
    )

    summary = manifest.summary_by_category

    assert_includes summary.keys, "bedroom"
    assert_includes summary.keys, "bathroom"
    assert_includes summary.keys, "living_room"

    bedroom_summary = summary["bedroom"]
    assert_includes bedroom_summary, { name: "Queen Bed", quantity: 1 }
    assert_includes bedroom_summary, { name: "Nightstand", quantity: 2 }

    assert_equal [{ name: "Bath Towel", quantity: 4 }], summary["bathroom"]
  end

  def test_summary_by_category_handles_uncategorized
    manifest = Stow::Housing::DeploymentManifest.generate_from_template(
      deployment: @deployment,
      template_items: @template_items
    )
    manifest.add_item(name: "Mystery Item")

    summary = manifest.summary_by_category

    assert_equal [{ name: "Mystery Item", quantity: 1 }], summary["uncategorized"]
  end
end
