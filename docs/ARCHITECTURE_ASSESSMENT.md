# B2B Temporary Housing: Architecture Assessment & Gap Analysis

**Document Version:** 1.0  
**Date:** 2026-08-20  
**Author:** Architecture Team

## Executive Summary

This document assesses the current state of Stowzilla's technology stack and identifies gaps that must be addressed to support the B2B Temporary Housing Inventory Management system. The system will enable property managers to track furnished housing units, manage deployments (move-ins), coordinate inspections, handle exceptions, and maintain asset custody records.

### Key Findings

1. **Stow gem is greenfield** — Currently an empty scaffold, providing a clean slate for domain-specific abstractions
2. **Belt + ActiveItem provide solid foundations** — Serverless framework and DynamoDB ORM are mature and production-ready
3. **Multi-tenancy is the primary gap** — No existing patterns for organization isolation or role-based access
4. **Mobile inspection workflow requires new patterns** — Offline-capable state machines, photo evidence handling
5. **Asset tracking needs event sourcing** — Custody chain requires immutable audit trail

---

## 1. Current State Assessment

### 1.1 Technology Stack Overview

| Component | Version | Status | Purpose |
|-----------|---------|--------|---------|
| **Stow** | 0.0.3 | Empty scaffold | Domain library for storage/inventory utilities |
| **Belt** | 0.0.x | Production | Serverless framework (routing, controllers, Lambda) |
| **ActiveItem** | 0.0.x | Production | DynamoDB ORM (models, queries, associations) |
| **Conveyor Belt** | 0.0.x | Production | Terraform provider (Lambda, API Gateway, IAM) |

### 1.2 Belt Framework Capabilities

**Available:**
- BeltController with callbacks, strong parameters, error handling
- Lambda handler with observability, CORS, error wrapping
- Action router with route manifests
- Structured logging and CloudWatch metrics (EMF)
- CLI for console, routes, and deployment
- Automated pre-deploy backups (DynamoDB, Cognito, S3)

**Missing for B2B Housing:**
- Authorization middleware / policy enforcement
- Multi-tenant request scoping
- File upload handling (S3 presigned URLs)
- Background job scheduling

### 1.3 ActiveItem Capabilities

**Available:**
- CRUD operations with primary key and GSI support
- Validations (presence, uniqueness, custom)
- Associations (belongs_to, has_many)
- Transactions (put, update, delete in atomic batch)
- Pagination with cursor-based navigation
- Composed values (address value objects)
- Scopes and query chaining

**Missing for B2B Housing:**
- Soft delete / archival pattern
- Audit logging (created_by, updated_by, timestamps)
- Polymorphic associations
- Event sourcing primitives
- Full-text search integration

### 1.4 Infrastructure Capabilities (Conveyor Belt)

**Available:**
- Lambda function packaging
- API Gateway route generation
- DynamoDB table creation with GSIs
- IAM policy generation for table access
- PITR and deletion protection

**Missing for B2B Housing:**
- S3 bucket provisioning for uploads
- SQS/EventBridge for async processing
- Cognito user pool configuration
- CloudFront distribution for static assets

---

## 2. B2B Housing Domain Requirements

### 2.1 Domain Model Overview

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

### 2.2 Core Functional Requirements

| Domain | Requirements |
|--------|--------------|
| **Organization Management** | Multi-tenant isolation, role hierarchy (Admin, Manager, Inspector) |
| **Property Hierarchy** | Properties → Units with flexible metadata, address handling |
| **Furnishing Templates** | Reusable item lists, version control, unit assignment |
| **Deployment Lifecycle** | Pending → Active → Recovered state machine, manifest generation |
| **Inspections** | Template-driven tasks, photo evidence, offline capability |
| **Asset Custody** | Immutable event log, QR/barcode integration, reconciliation |
| **Work Orders** | Exception tracking, assignment, resolution workflow |
| **Reporting** | Readiness dashboard, sanitized inspection reports |

### 2.3 Non-Functional Requirements

| Requirement | Target | Rationale |
|-------------|--------|-----------|
| **Tenant Isolation** | Strict data separation | B2B compliance, audit requirements |
| **Offline Support** | Mobile inspections work offline | Field inspectors in basements, rural areas |
| **Audit Trail** | Full change history | Liability protection, dispute resolution |
| **Photo Storage** | Unlimited with 90-day retention | Evidence for damage claims |
| **Response Time** | < 500ms p95 for API calls | Mobile app responsiveness |

---

## 3. Gap Analysis

### 3.1 Critical Gaps (Must Address in Phase 1)

#### Gap 1: Multi-Tenancy Pattern

**Current State:** No tenant isolation — all data in shared namespace  
**Required State:** Organization-scoped data with enforced boundaries

**Recommendation:**
```ruby
# Every model includes organization_id as partition key prefix
class Unit < ActiveItem::Base
  self.primary_key = :unit_id
  
  attr_accessor :organization_id, :property_id, :unit_number, :status
  
  # Composite partition key pattern
  def self.table_partition_key
    ->(attrs) { "ORG##{attrs[:organization_id]}" }
  end
end
```

**Impact:** All B2B Housing models must follow this pattern. Controller layer needs tenant extraction from auth context.

#### Gap 2: Authorization Framework

**Current State:** No authorization beyond authentication  
**Required State:** Role-based access control with resource-level permissions

**Recommendation:** Implement a lightweight policy module in Stow:
```ruby
module Stow
  module Authorization
    class Policy
      def initialize(user, resource)
        @user = user
        @resource = resource
      end
      
      def can?(action)
        # Override in subclasses
        false
      end
    end
  end
end
```

**Impact:** New dependency for all controllers. Define policies per resource type.

#### Gap 3: Audit Logging

**Current State:** No automatic tracking of changes  
**Required State:** created_at, updated_at, created_by, updated_by on all records

**Recommendation:** ActiveItem concern or base class extension:
```ruby
module Stow
  module Auditable
    def self.included(base)
      base.attr_accessor :created_at, :updated_at, :created_by, :updated_by
      base.before_create :set_created_audit_fields
      base.before_save :set_updated_audit_fields
    end
  end
end
```

**Impact:** All models inherit. Requires thread-local or request-scoped current user.

### 3.2 Significant Gaps (Address in Phase 2-3)

#### Gap 4: Photo Upload Pipeline

**Current State:** No file handling  
**Required State:** Secure upload to S3 with thumbnails and metadata

**Recommendation:**
1. Generate presigned S3 URLs from API
2. Client uploads directly to S3
3. Lambda trigger processes uploads (resize, extract metadata)
4. Store S3 keys in PhotoEvidence model

**Infrastructure Required:**
- S3 bucket with lifecycle policies
- Lambda function for image processing
- CloudFront for serving images

#### Gap 5: State Machine Support

**Current State:** No formal state management  
**Required State:** Deployment and Inspection state machines with transitions and guards

**Recommendation:** Lightweight state machine in Stow:
```ruby
module Stow
  module StateMachine
    def self.included(base)
      base.extend(ClassMethods)
    end
    
    module ClassMethods
      def state_machine(attribute, &block)
        # Define states, transitions, guards
      end
    end
  end
end
```

**Impact:** Deployment model (pending → active → recovered), Inspection model (draft → in_progress → completed)

#### Gap 6: Event Sourcing for Asset Custody

**Current State:** No event sourcing  
**Required State:** Immutable append-only log for custody chain

**Recommendation:** Separate event store pattern:
```ruby
class AssetCustodyEvent < ActiveItem::Base
  # Immutable — no update, no delete
  self.primary_key = :event_id
  
  attr_accessor :asset_id, :event_type, :actor_id, :timestamp, :metadata
  
  validates :event_type, inclusion: { in: %w[checked_out checked_in transferred damaged disposed] }
  
  # Prevent modifications
  def readonly?
    persisted?
  end
end
```

**Impact:** Asset queries must aggregate events to derive current state.

### 3.3 Minor Gaps (Address as Needed)

| Gap | Description | Mitigation |
|-----|-------------|------------|
| Soft Delete | Need to archive without destroying | Add `deleted_at` pattern, query scope |
| Search | Full-text search on addresses, notes | Use DynamoDB contains or external search service |
| Notifications | Push to mobile, email alerts | SNS/SES integration, separate service |
| Batch Operations | Bulk imports, exports | SQS queue with worker Lambda |

---

## 4. Proposed Architecture

### 4.1 Module Structure

```
stow/
├── lib/
│   └── stow/
│       ├── version.rb
│       ├── multi_tenancy.rb      # Organization scoping
│       ├── authorization/
│       │   ├── policy.rb         # Base policy class
│       │   └── role.rb           # Role definitions
│       ├── auditable.rb          # Audit logging concern
│       ├── state_machine.rb      # State machine DSL
│       ├── uploads/
│       │   ├── presigner.rb      # S3 presigned URLs
│       │   └── processor.rb      # Image processing
│       └── events/
│           ├── event_store.rb    # Append-only store
│           └── projector.rb      # Event aggregation
├── spec/
└── docs/
```

### 4.2 Data Model Patterns

**Partition Key Strategy:**

All B2B Housing tables use organization-prefixed partition keys for tenant isolation:

```
# Units table
PK: ORG#<org_id>
SK: UNIT#<unit_id>

# Deployments table
PK: ORG#<org_id>
SK: DEPLOY#<deployment_id>

# Or nested:
PK: ORG#<org_id>#UNIT#<unit_id>
SK: DEPLOY#<deployment_id>
```

**GSI Strategy:**

| Index | Purpose | Key Schema |
|-------|---------|------------|
| PropertyIndex | List units by property | PK: property_id, SK: unit_id |
| StatusIndex | Filter by status | PK: org_id#status, SK: updated_at |
| DeploymentIndex | Active deployments | PK: org_id#deployment_status, SK: move_in_date |

### 4.3 API Design Principles

1. **RESTful resources** with organization context in path or token
2. **JSON:API** or similar envelope for consistency
3. **Pagination** via cursor tokens (not offset)
4. **Versioning** via Accept header or path prefix
5. **Idempotency** for POST/PUT via client-provided keys

### 4.4 Security Model

```
┌─────────────────────────────────────────────────────┐
│                    API Gateway                       │
│  (Cognito Authorizer → JWT validation)              │
└─────────────────────────────────────────────────────┘
                         │
                         ▼
┌─────────────────────────────────────────────────────┐
│                  Lambda Handler                      │
│  1. Extract org_id from JWT claims                  │
│  2. Set RequestContext.current_organization         │
│  3. Pass to controller                              │
└─────────────────────────────────────────────────────┘
                         │
                         ▼
┌─────────────────────────────────────────────────────┐
│                   Controller                         │
│  1. Authorize action via Policy                     │
│  2. Scope all queries to organization               │
│  3. Return only owned resources                     │
└─────────────────────────────────────────────────────┘
```

---

## 5. Implementation Roadmap

### Phase 1: Foundation (Weeks 1-3)

| Task | Deliverable | Owner |
|------|-------------|-------|
| 1a | Organization, Property, Unit models | Phase 1a card |
| 1b | FurnishingTemplate model | Phase 1b card |
| 1c | Deployment lifecycle model | Phase 1c card |
| 1d | Manifest generation | Phase 1d card |
| 1e | Role & authorization framework | Phase 1e card |

**Dependencies:** None (greenfield)

### Phase 2: Inspections (Weeks 4-6)

| Task | Deliverable | Owner |
|------|-------------|-------|
| 2a | InspectionTemplate, TaskType models | Phase 2a card |
| 2b | Mobile inspection runner | Phase 2b card |
| 2c | Photo evidence upload pipeline | Phase 2c card |

**Dependencies:** Phase 1 complete (need deployments to inspect)

### Phase 3: Operations (Weeks 7-9)

| Task | Deliverable | Owner |
|------|-------------|-------|
| 3a | WorkOrder model, exception handling | Phase 3a card |
| 3b | Readiness calculation | Phase 3b card |
| 3c | Operations dashboard | Phase 3c card |
| 3d | Deployment detail workspace | Phase 3d card |
| 3e | Sanitized inspection reports | Phase 3e card |

**Dependencies:** Phase 2 complete (need inspections for readiness)

### Phase 4: Asset Tracking (Weeks 10-12)

| Task | Deliverable | Owner |
|------|-------------|-------|
| 4a | AssetCustodyEvent model | Phase 4a card |
| 4b | QR/barcode scan workflows | Phase 4b card |
| 4c | Recovery reconciliation | Phase 4c card |

**Dependencies:** Phase 1 complete (need deployments and units)

### Supporting Cards (Parallel)

- Notifications integration
- Development seed data & factories
- Secure access credentials system

---

## 6. Risk Assessment

| Risk | Likelihood | Impact | Mitigation |
|------|------------|--------|------------|
| Multi-tenant data leak | Medium | Critical | Enforce org scoping in base query class, integration tests |
| Offline sync conflicts | High | Medium | Last-write-wins with conflict detection, manual resolution UI |
| Photo storage costs | Medium | Low | Lifecycle policies, thumbnail-only retention after 90 days |
| Performance at scale | Low | Medium | GSI strategy reviewed, load testing before launch |
| Audit compliance gaps | Medium | High | Legal review of retention requirements per jurisdiction |

---

## 7. Decision Log

| ID | Decision | Rationale | Date |
|----|----------|-----------|------|
| ADR-001 | Use organization_id as partition key prefix | DynamoDB best practice for tenant isolation, enables parallel scans | 2026-08-20 |
| ADR-002 | Implement authorization in Stow, not Belt | Domain-specific policies belong in domain library | 2026-08-20 |
| ADR-003 | Event sourcing only for asset custody | Full event sourcing is overkill for other entities; custody chain requires immutability | 2026-08-20 |
| ADR-004 | Client-direct S3 uploads with presigned URLs | Avoids Lambda payload limits, reduces latency | 2026-08-20 |
| ADR-005 | State machine in Stow for deployment lifecycle | Standard pattern needed across multiple entities | 2026-08-20 |

---

## 8. Open Questions

1. **Cognito vs. external IdP** — Will B2B clients federate their own identity providers?
2. **Offline inspection duration** — How long can inspectors be offline before sync is required?
3. **Asset depreciation tracking** — Is financial depreciation in scope or separate system?
4. **Integration with existing PMS** — Any property management system integrations needed?
5. **White-label requirements** — Do B2B clients need custom branding?

---

## Appendix A: Glossary

| Term | Definition |
|------|------------|
| **Deployment** | A furnished unit assigned to a guest for a specific period |
| **Manifest** | List of expected items in a unit at deployment time |
| **Inspection** | Verification of unit condition at move-in, move-out, or periodic |
| **Custody Event** | Record of asset ownership transfer or status change |
| **Furnishing Template** | Reusable list of items for a unit type |

## Appendix B: Reference Documents

- Belt Framework README
- ActiveItem README
- Conveyor Belt Terraform Provider documentation
- AWS DynamoDB Best Practices
