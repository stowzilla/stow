# Stow

A domain library for B2B temporary housing inventory management by [Stowzilla](https://stowzilla.com).

## Installation

```ruby
gem "stow"
```

## Usage

```ruby
require "stow"
```

### State Machine

Stow provides a lightweight state machine DSL for defining lifecycle workflows:

```ruby
class Order
  include Stow::StateMachine

  state_machine :status do
    state :pending, initial: true
    state :processing
    state :completed
    state :cancelled

    transition :process, from: :pending, to: :processing
    transition :complete, from: :processing, to: :completed
    transition :cancel, from: [:pending, :processing], to: :cancelled, guard: :can_cancel?
  end

  def initialize
    initialize_state_machine(:status)
  end

  def can_cancel?
    # Custom logic
    true
  end
end

order = Order.new
order.status          # => :pending
order.pending?        # => true
order.can_process?    # => true
order.process!        # transitions to :processing
order.available_transitions # => [:complete, :cancel]
```

### Housing Module

The Housing module provides domain models for managing B2B temporary housing:

#### Deployment

A Deployment represents a furnished unit assigned to a guest for a specific period:

```ruby
deployment = Stow::Housing::Deployment.new(
  organization_id: "org_acme",      # Required for multi-tenant isolation
  unit_id: "unit_101",
  guest_name: "Alice Smith",
  move_in_date: Date.new(2026, 9, 1),
  move_out_date: Date.new(2026, 9, 30),
  # Optional:
  property_id: "prop_downtown",
  guest_email: "alice@example.com",
  guest_phone: "+1-555-123-4567",
  notes: "VIP guest",
  metadata: { source: "booking_api" }
)

# Check initial state
deployment.status     # => :pending
deployment.pending?   # => true
deployment.occupying? # => false

# Activate on move-in
deployment.can_activate?  # => true
deployment.activate!
deployment.active?        # => true
deployment.occupying?     # => true
deployment.activated_at   # => Time object

# Extend the stay
deployment.update(move_out_date: Date.new(2026, 10, 15))

# Recover after move-out
deployment.recover!
deployment.recovered? # => true
deployment.terminal?  # => true
deployment.recovered_at # => Time object

# Or cancel before activation
other_deployment = Stow::Housing::Deployment.new(...)
other_deployment.cancel!(reason: "Guest cancelled booking")
other_deployment.cancelled?         # => true
other_deployment.cancellation_reason # => "Guest cancelled booking"
```

#### Deployment Lifecycle

```
┌─────────┐     activate!      ┌─────────┐     recover!      ┌───────────┐
│ pending │ ─────────────────> │ active  │ ─────────────────>│ recovered │
└─────────┘                    └─────────┘                   └───────────┘
     │
     │ cancel!
     │
     ▼
┌───────────┐
│ cancelled │
└───────────┘
```

#### Multi-Tenant Support

Deployments use organization-prefixed keys for DynamoDB tenant isolation:

```ruby
deployment.partition_key  # => "ORG#org_acme"
deployment.sort_key       # => "DEPLOY#deploy_abc123"
```

#### Serialization

Deployments can be serialized to/from hashes for persistence:

```ruby
# Serialize for storage
hash = deployment.to_h

# Restore from storage
restored = Stow::Housing::Deployment.from_h(hash)
```

#### Deployment Manifest

A DeploymentManifest captures the expected items for a deployment, typically generated from a FurnishingTemplate:

```ruby
# Generate manifest from template items
manifest = Stow::Housing::DeploymentManifest.generate_from_template(
  deployment: deployment,
  template_items: [
    { name: "Queen Bed", category: "bedroom", quantity: 1, sku: "BED-Q-001" },
    { name: "Nightstand", category: "bedroom", quantity: 2 },
    { name: "Bath Towel", category: "bathroom", quantity: 4 },
    { name: "Sofa", category: "living_room", quantity: 1, unit_cost: 599.99 }
  ],
  template_id: "template_standard_1br",
  template_version: 1
)

# Query manifest
manifest.item_count     # => 8 (sum of quantities)
manifest.unique_items   # => 4 (distinct items)
manifest.categories     # => ["bathroom", "bedroom", "living_room"]

# Find items
manifest.items_by_category("bedroom")  # => [bed, nightstand]
manifest.find_item("item_abc123")      # => ManifestItem or nil

# Modify before finalizing
manifest.add_item(name: "Desk Lamp", category: "bedroom")
manifest.remove_item("item_xyz")

# Lock manifest for inspection use
manifest.finalize!
manifest.finalized?  # => true
# Further modifications raise ImmutableManifestError

# Regenerate from updated template
new_manifest = manifest.regenerate(
  template_items: updated_items,
  template_version: 2
)
new_manifest.version  # => 2
```

#### Manifest Item

Individual items within a manifest track quantities, costs, and optional serial numbers:

```ruby
item = Stow::Housing::ManifestItem.new(
  name: "55\" Smart TV",
  category: "living_room",
  quantity: 1,
  sku: "TV-55-SMART",
  serial_number: "SN-12345",  # For high-value tracked items
  unit_cost: 499.99,
  notes: "Wall-mounted"
)

item.total_cost   # => 499.99
item.serialized?  # => true (has serial number)
```

## Architecture

See [docs/ARCHITECTURE_ASSESSMENT.md](docs/ARCHITECTURE_ASSESSMENT.md) for the full design and gap analysis.

See [docs/EPIC_B2B_HOUSING.md](docs/EPIC_B2B_HOUSING.md) for the implementation roadmap.

## Development

```bash
bundle install
rake test
```

## License

The gem is available as open source under the terms of the [MIT License](LICENSE.txt).
