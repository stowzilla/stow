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

## [0.0.3] - 2026-05-20

### Changed

- Bumped version to skip yanked versions from previous gem owner

## [0.0.2] - 2026-05-20

### Changed

- Version bump (0.0.1 was yanked by previous owner)

## [0.0.1] - 2026-05-20

### Added

- Initial gem scaffold
