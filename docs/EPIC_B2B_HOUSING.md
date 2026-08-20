# Epic: B2B Temporary Housing Inventory Management

**Epic ID:** Fizzy #1127  
**Status:** In Progress  
**Created:** 2026-08-20  
**Owner:** Stowzilla Engineering

## Overview

This epic covers the implementation of a B2B Temporary Housing Inventory Management system within the Stow gem. The system enables property managers to:

- Track furnished housing units across multiple properties
- Manage deployment lifecycles (move-in through recovery)
- Coordinate inspections with photo evidence
- Handle exceptions via work orders
- Maintain asset custody audit trails

The implementation is organized into phases, each delivered as a separate Fizzy card with its own PR.

## Business Context

Stowzilla's B2B customers (property management companies, corporate housing providers) need to manage furnished units at scale. The current consumer-focused tooling doesn't support:

- Multi-tenant organization isolation
- Property/unit hierarchy management
- Standardized furnishing templates
- Mobile inspection workflows
- Asset tracking and custody chains

This epic addresses these gaps by building domain primitives in the Stow gem that other services can consume.

## Architecture

See [ARCHITECTURE_ASSESSMENT.md](./ARCHITECTURE_ASSESSMENT.md) for the detailed gap analysis and design decisions.

### Key Technical Decisions

| Decision | Rationale |
|----------|-----------|
| Organization-prefixed partition keys | DynamoDB best practice for tenant isolation |
| Authorization in Stow (not Belt) | Domain-specific policies belong in domain library |
| Event sourcing for asset custody only | Custody chain requires immutability; overkill elsewhere |
| Client-direct S3 uploads | Avoids Lambda payload limits, reduces latency |
| State machines in Stow | Standard pattern needed for deployment lifecycle |

## Phased Implementation

### Phase 0: Foundation Assessment

| Card | Title | Status |
|------|-------|--------|
| [#1128](https://app.fizzy.do/card/1128) | Architecture Assessment & Gap Analysis | ✅ Complete |

### Phase 1: Core Domain Models (Weeks 1-3)

| Card | Title | Status |
|------|-------|--------|
| [#1129](https://app.fizzy.do/card/1129) | Phase 1a: Organization, Property & Unit Models | 🔲 Pending |
| [#1130](https://app.fizzy.do/card/1130) | Phase 1b: Furnishing Templates | 🔲 Pending |
| [#1131](https://app.fizzy.do/card/1131) | Phase 1c: Deployment Model & Lifecycle | 🔲 Pending |
| [#1132](https://app.fizzy.do/card/1132) | Phase 1d: Deployment Manifest Generation | 🔲 Pending |
| [#1133](https://app.fizzy.do/card/1133) | Phase 1e: Roles & Authorization | 🔲 Pending |

**Phase 1 Dependencies:** None (greenfield)

### Phase 2: Inspections (Weeks 4-6)

| Card | Title | Status |
|------|-------|--------|
| [#1134](https://app.fizzy.do/card/1134) | Phase 2a: Inspection Templates & Task Types | 🔲 Pending |
| [#1135](https://app.fizzy.do/card/1135) | Phase 2b: Mobile Inspection Runner | 🔲 Pending |
| [#1136](https://app.fizzy.do/card/1136) | Phase 2c: Photographic Evidence System | 🔲 Pending |

**Phase 2 Dependencies:** Phase 1 complete (need deployments to inspect)

### Phase 3: Operations (Weeks 7-9)

| Card | Title | Status |
|------|-------|--------|
| [#1137](https://app.fizzy.do/card/1137) | Phase 3a: Exceptions & Work Orders | 🔲 Pending |
| [#1138](https://app.fizzy.do/card/1138) | Phase 3b: Readiness Calculation & Manager Approval | 🔲 Pending |
| [#1139](https://app.fizzy.do/card/1139) | Phase 3c: Operations Dashboard | 🔲 Pending |
| [#1140](https://app.fizzy.do/card/1140) | Phase 3d: Deployment Detail Workspace | 🔲 Pending |
| [#1141](https://app.fizzy.do/card/1141) | Phase 3e: Sanitized Inspection Reports | 🔲 Pending |

**Phase 3 Dependencies:** Phase 2 complete (need inspections for readiness)

### Phase 4: Asset Tracking (Weeks 10-12)

| Card | Title | Status |
|------|-------|--------|
| [#1143](https://app.fizzy.do/card/1143) | Phase 4a: Asset Custody Events | 🔲 Pending |
| [#1144](https://app.fizzy.do/card/1144) | Phase 4b: QR/Barcode Scan Workflows | 🔲 Pending |
| [#1145](https://app.fizzy.do/card/1145) | Phase 4c: Recovery Reconciliation & Disposition | 🔲 Pending |

**Phase 4 Dependencies:** Phase 1 complete (need deployments and units)

### Supporting Work (Parallel)

| Card | Title | Status |
|------|-------|--------|
| [#1142](https://app.fizzy.do/card/1142) | Secure Access Credentials System | 🔲 Pending |
| [#1146](https://app.fizzy.do/card/1146) | Notifications Integration | 🔲 Pending |
| [#1147](https://app.fizzy.do/card/1147) | Development Seed Data & Factories | 🔲 Pending |

## Domain Model

```
Organization
├── Property
│   └── Unit
│       ├── FurnishingTemplate (assignment)
│       ├── Deployment (lifecycle: pending → active → recovered)
│       │   ├── DeploymentManifest (expected items)
│       │   └── Inspection
│       │       ├── InspectionTask
│       │       └── PhotoEvidence
│       └── AssetCustodyEvent (immutable log)
├── FurnishingTemplate (reusable item lists)
│   └── FurnishingItem
├── InspectionTemplate (reusable task lists)
│   └── TaskType
├── User (with roles)
└── WorkOrder (exceptions)
```

## Module Structure

```
stow/
├── lib/
│   └── stow/
│       ├── version.rb
│       ├── multi_tenancy.rb        # Organization scoping
│       ├── authorization/
│       │   ├── policy.rb           # Base policy class
│       │   └── role.rb             # Role definitions
│       ├── auditable.rb            # Audit logging concern
│       ├── state_machine.rb        # State machine DSL
│       ├── uploads/
│       │   ├── presigner.rb        # S3 presigned URLs
│       │   └── processor.rb        # Image processing
│       └── events/
│           ├── event_store.rb      # Append-only store
│           └── projector.rb        # Event aggregation
└── spec/
```

## Risk Register

| Risk | Likelihood | Impact | Mitigation |
|------|------------|--------|------------|
| Multi-tenant data leak | Medium | Critical | Enforce org scoping in base query class, integration tests |
| Offline sync conflicts | High | Medium | Last-write-wins with conflict detection, manual resolution UI |
| Photo storage costs | Medium | Low | Lifecycle policies, thumbnail-only retention after 90 days |
| Performance at scale | Low | Medium | GSI strategy reviewed, load testing before launch |

## Open Questions

1. **Cognito vs. external IdP** — Will B2B clients federate their own identity providers?
2. **Offline inspection duration** — How long can inspectors be offline before sync is required?
3. **Asset depreciation tracking** — Is financial depreciation in scope or separate system?
4. **Integration with existing PMS** — Any property management system integrations needed?
5. **White-label requirements** — Do B2B clients need custom branding?

## Success Metrics

- [ ] All Phase 1-4 cards completed and merged
- [ ] Test coverage > 90% for core domain models
- [ ] Multi-tenant isolation validated via integration tests
- [ ] Mobile inspection workflow demo with stakeholders
- [ ] Asset custody audit trail meets compliance requirements

## References

- [Architecture Assessment](./ARCHITECTURE_ASSESSMENT.md)
- [Belt Framework Documentation](https://github.com/stowzilla/belt)
- [ActiveItem Documentation](https://github.com/stowzilla/activeitem)
- [Conveyor Belt Provider](https://github.com/stowzilla/terraform-provider-conveyor-belt)
