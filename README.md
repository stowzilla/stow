# Stow

A storage utilities library by [Stowzilla](https://stowzilla.com).

## Overview

Stow provides domain primitives for inventory and asset management, with a focus on B2B temporary housing workflows. The library includes:

- **Multi-tenancy** — Organization-scoped data isolation
- **Authorization** — Role-based access control policies
- **Audit Logging** — Automatic change tracking
- **State Machines** — Deployment and inspection lifecycle management
- **Event Sourcing** — Immutable asset custody audit trails
- **Upload Handling** — S3 presigned URL generation

## B2B Temporary Housing

The primary use case for Stow is the B2B Temporary Housing Inventory Management system. See the [Epic documentation](docs/EPIC_B2B_HOUSING.md) for the full specification and implementation roadmap.

### Key Features

- Property and unit hierarchy management
- Furnishing templates (reusable item lists)
- Deployment lifecycle (pending → active → recovered)
- Mobile inspection workflows with photo evidence
- Work order exception handling
- Asset custody tracking with full audit trail

## Installation

```ruby
gem "stow"
```

## Usage

```ruby
require "stow"

# Multi-tenancy example
class Unit
  include Stow::MultiTenancy
  
  scope_by :organization_id
end

# Authorization example
class UnitPolicy < Stow::Authorization::Policy
  def show?
    user.organization_id == resource.organization_id
  end
end

# State machine example
class Deployment
  include Stow::StateMachine
  
  state_machine :status do
    state :pending, initial: true
    state :active
    state :recovered
    
    event :activate do
      transitions from: :pending, to: :active
    end
    
    event :recover do
      transitions from: :active, to: :recovered
    end
  end
end
```

## Documentation

- [Epic: B2B Temporary Housing](docs/EPIC_B2B_HOUSING.md) — Full project specification
- [Architecture Assessment](docs/ARCHITECTURE_ASSESSMENT.md) — Gap analysis and design decisions

## Development

After checking out the repo:

```bash
bundle install
bundle exec rake spec
```

## License

The gem is available as open source under the terms of the [MIT License](LICENSE.txt).
