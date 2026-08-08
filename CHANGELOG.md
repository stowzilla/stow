# Changelog

## 0.1.0

- Add `Stow::Ops::ListingPolicy` — enforces that listing creation in the ops
  app requires a qualifying customer action.
- Add `Stow::Ops::CustomerAction` — records customer-initiated actions that
  serve as prerequisites for ops workflows.
- Add `Stow::Ops::Listing` — represents a listing created in the ops context,
  always linked to the customer action that enabled it.

## 0.0.3

- Bump version to skip yanked versions from previous owner.
