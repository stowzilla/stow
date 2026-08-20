# frozen_string_literal: true

require_relative "housing/deployment"

module Stow
  # B2B Temporary Housing Inventory Management module.
  #
  # This module contains domain models and utilities for managing furnished
  # housing units in a multi-tenant B2B environment.
  #
  # @example
  #   deployment = Stow::Housing::Deployment.new(
  #     organization_id: "org_123",
  #     unit_id: "unit_456",
  #     guest_name: "John Doe",
  #     move_in_date: Date.today,
  #     move_out_date: Date.today + 30
  #   )
  #
  #   deployment.status # => :pending
  #   deployment.activate!
  #   deployment.status # => :active
  #
  module Housing
  end
end
