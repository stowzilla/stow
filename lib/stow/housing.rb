# frozen_string_literal: true

require_relative "housing/deployment"
require_relative "housing/manifest_item"
require_relative "housing/deployment_manifest"

module Stow
  # B2B Temporary Housing Inventory Management module.
  #
  # This module contains domain models and utilities for managing furnished
  # housing units in a multi-tenant B2B environment.
  #
  # ## Core Models
  #
  # - **Deployment**: Tracks a guest's stay lifecycle (pending → active → recovered)
  # - **DeploymentManifest**: Snapshot of expected items for a deployment
  # - **ManifestItem**: Individual item within a manifest
  #
  # @example Creating a deployment with manifest
  #   deployment = Stow::Housing::Deployment.new(
  #     organization_id: "org_123",
  #     unit_id: "unit_456",
  #     guest_name: "John Doe",
  #     move_in_date: Date.today,
  #     move_out_date: Date.today + 30
  #   )
  #
  #   # Generate manifest from furnishing template
  #   manifest = Stow::Housing::DeploymentManifest.generate_from_template(
  #     deployment: deployment,
  #     template_items: [
  #       { name: "Queen Bed", category: "bedroom", quantity: 1 },
  #       { name: "Nightstand", category: "bedroom", quantity: 2 },
  #       { name: "Bath Towel", category: "bathroom", quantity: 4 }
  #     ],
  #     template_id: "template_standard_1br"
  #   )
  #
  #   manifest.item_count    # => 7
  #   manifest.unique_items  # => 3
  #   manifest.finalize!     # Lock manifest for inspection use
  #
  module Housing
  end
end
