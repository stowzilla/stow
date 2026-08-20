# Changelog

## [Unreleased]

### Added

- `Stow::StateMachine` - Lightweight state machine DSL for defining lifecycle workflows
  - Define states with `state :name, initial: true`
  - Define transitions with `transition :name, from: :state, to: :other_state`
  - Support for guards, before/after callbacks
  - State query methods (`pending?`, `active?`)
  - Transition check methods (`can_activate?`, `can_cancel?`)
  - `available_transitions` for listing valid transitions from current state
  - State history tracking via `state_transitions`

- `Stow::Housing` module - B2B Temporary Housing domain models
  - `Stow::Housing::Deployment` - Represents a guest's stay in a furnished unit
    - Lifecycle states: pending → active → recovered (or cancelled)
    - Multi-tenant support with organization-scoped partition keys
    - Serialization via `to_h` and `from_h` for persistence
    - Timestamp tracking for activation, recovery, and cancellation

  - `Stow::Housing::DeploymentManifest` - Snapshot of expected items for a deployment
    - Generate from template items via `generate_from_template`
    - Track template source with `template_id` and `template_version`
    - Query methods: `item_count`, `unique_items`, `categories`, `items_by_category`
    - Modify before finalizing: `add_item`, `remove_item`, `find_item`
    - Lock manifest with `finalize!` to prevent modifications
    - Create new versions via `regenerate` with updated template
    - Serialization via `to_h` and `from_h` for persistence
    - Summary generation via `summary_by_category`

  - `Stow::Housing::ManifestItem` - Individual item within a manifest
    - Track name, category, quantity, SKU, barcode, serial number
    - Cost tracking via `unit_cost` and `total_cost`
    - Serialized item detection via `serialized?`

  - `Stow::Housing::ImmutableManifestError` - Error for modifying finalized manifests

## [0.0.3] - 2026-05-20

### Changed

- Bumped version to skip yanked versions from previous gem owner

## [0.0.2] - 2026-05-20

### Changed

- Version bump (0.0.1 was yanked by previous owner)

## [0.0.1] - 2026-05-20

### Added

- Initial gem scaffold
