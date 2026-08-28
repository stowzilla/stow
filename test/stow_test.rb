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

  def test_version_is_current
    assert_equal "0.0.3", Stow::VERSION
  end

  def test_version_is_frozen
    assert_predicate Stow::VERSION, :frozen?
  end

  def test_stow_is_a_module
    assert_kind_of Module, Stow
  end

  def test_stow_module_name
    assert_equal "Stow", Stow.name
  end

  def test_stow_module_is_not_a_class
    refute_kind_of Class, Stow
  end

  def test_version_constant_is_defined
    assert Stow.const_defined?(:VERSION)
  end

  def test_version_parts_are_numeric
    parts = Stow::VERSION.split(".")
    assert_equal 3, parts.length
    parts.each do |part|
      assert_match(/\A\d+\z/, part, "Version part '#{part}' should be numeric")
    end
  end
end
