# frozen_string_literal: true

require "minitest/autorun"
require_relative "../../lib/stow"

class StateMachineTest < Minitest::Test
  # Test class that uses the state machine
  class TrafficLight
    include Stow::StateMachine

    attr_reader :color_changes

    state_machine :color do
      state :red, initial: true
      state :yellow
      state :green

      transition :go, from: :red, to: :green
      transition :caution, from: :green, to: :yellow
      transition :stop, from: :yellow, to: :red
    end

    def initialize
      @color_changes = []
      initialize_state_machine(:color)
    end
  end

  # Test class with guards and callbacks
  class Door
    include Stow::StateMachine

    attr_reader :locked, :events

    state_machine :position do
      state :closed, initial: true
      state :open

      transition :open_door,
                 from: :closed,
                 to: :open,
                 guard: :unlocked?,
                 before: :log_opening,
                 after: :log_opened

      transition :close_door,
                 from: :open,
                 to: :closed
    end

    def initialize(locked: false)
      @locked = locked
      @events = []
      initialize_state_machine(:position)
    end

    def unlock
      @locked = false
    end

    def lock
      @locked = true
    end

    def unlocked?
      !@locked
    end

    private

    def log_opening(_old, _new)
      @events << :opening
    end

    def log_opened(_old, _new)
      @events << :opened
    end
  end

  # Test class with multiple source states
  class Workflow
    include Stow::StateMachine

    state_machine :stage do
      state :draft, initial: true
      state :review
      state :approved
      state :rejected

      transition :submit, from: :draft, to: :review
      transition :approve, from: :review, to: :approved
      transition :reject, from: :review, to: :rejected
      transition :revise, from: [:approved, :rejected], to: :draft
    end

    def initialize
      initialize_state_machine(:stage)
    end
  end

  def test_initial_state
    light = TrafficLight.new
    assert_equal :red, light.color
  end

  def test_state_query_methods
    light = TrafficLight.new
    assert light.red?
    refute light.green?
    refute light.yellow?
  end

  def test_valid_transition
    light = TrafficLight.new
    light.go!
    assert_equal :green, light.color
    assert light.green?
  end

  def test_transition_sequence
    light = TrafficLight.new
    assert_equal :red, light.color

    light.go!
    assert_equal :green, light.color

    light.caution!
    assert_equal :yellow, light.color

    light.stop!
    assert_equal :red, light.color
  end

  def test_invalid_transition_raises_error
    light = TrafficLight.new
    assert_raises(Stow::StateMachine::InvalidTransitionError) do
      light.stop! # Can't stop from red
    end
  end

  def test_can_transition_methods
    light = TrafficLight.new
    assert light.can_go?
    refute light.can_caution?
    refute light.can_stop?

    light.go!
    refute light.can_go?
    assert light.can_caution?
    refute light.can_stop?
  end

  def test_available_transitions
    light = TrafficLight.new
    assert_equal [:go], light.available_transitions

    light.go!
    assert_equal [:caution], light.available_transitions

    light.caution!
    assert_equal [:stop], light.available_transitions
  end

  def test_state_history
    light = TrafficLight.new
    light.go!
    light.caution!

    assert_equal 2, light.state_transitions.length
    assert_equal :red, light.state_transitions[0][:from]
    assert_equal :green, light.state_transitions[0][:to]
    assert_equal :go, light.state_transitions[0][:transition]
  end

  def test_guard_blocks_transition
    door = Door.new(locked: true)
    refute door.can_open_door?

    assert_raises(Stow::StateMachine::InvalidTransitionError) do
      door.open_door!
    end
  end

  def test_guard_allows_transition_when_met
    door = Door.new(locked: true)
    door.unlock
    assert door.can_open_door?
    door.open_door!
    assert door.open?
  end

  def test_callbacks_are_executed
    door = Door.new(locked: false)
    door.open_door!

    assert_equal [:opening, :opened], door.events
  end

  def test_multiple_from_states
    workflow = Workflow.new
    workflow.submit!
    workflow.approve!

    assert workflow.can_revise?
    workflow.revise!
    assert workflow.draft?
  end

  def test_multiple_from_states_rejected_path
    workflow = Workflow.new
    workflow.submit!
    workflow.reject!

    assert workflow.can_revise?
    workflow.revise!
    assert workflow.draft?
  end

  def test_error_contains_transition_details
    light = TrafficLight.new
    error = assert_raises(Stow::StateMachine::InvalidTransitionError) do
      light.caution!
    end

    assert_equal :caution, error.transition
    assert_equal :red, error.from_state
    assert_equal :yellow, error.to_state
  end

  def test_class_methods_return_machine_definition
    machine = TrafficLight.state_machine_for(:color)
    assert_instance_of Stow::StateMachine::Machine, machine
    assert_equal [:red, :yellow, :green], machine.states
    assert_equal :red, machine.initial_state
  end
end
