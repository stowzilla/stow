# frozen_string_literal: true

require "test_helper"

class StowTest < Minitest::Test
  def test_that_it_has_a_version_number
    refute_nil Stow::VERSION
  end

  def test_version_is_a_string
    assert_kind_of String, Stow::VERSION
  end

  def test_version_follows_semver_format
    assert_match(/\A\d+\.\d+\.\d+\z/, Stow::VERSION)
  end

  def test_stow_is_a_module
    assert_kind_of Module, Stow
  end
end
