# frozen_string_literal: true

module Stow
  # Lightweight state machine DSL for domain models.
  #
  # This module provides a declarative way to define states, transitions, and
  # guards for models that have lifecycle workflows (e.g., Deployment, Inspection).
  #
  # @example
  #   class Deployment
  #     include Stow::StateMachine
  #
  #     state_machine :status do
  #       state :pending, initial: true
  #       state :active
  #       state :recovered
  #
  #       transition :activate, from: :pending, to: :active
  #       transition :recover, from: :active, to: :recovered
  #     end
  #   end
  #
  #   deployment = Deployment.new
  #   deployment.status # => :pending
  #   deployment.can_activate? # => true
  #   deployment.activate! # transitions to :active
  #
  module StateMachine
    def self.included(base)
      base.extend(ClassMethods)
    end

    module ClassMethods
      # Define a state machine for an attribute.
      #
      # @param attribute [Symbol] the attribute name to use for state storage
      # @yield block for defining states and transitions
      def state_machine(attribute, &block)
        @state_machines ||= {}
        machine = Machine.new(attribute)
        machine.instance_eval(&block)
        @state_machines[attribute] = machine

        # Define the attribute reader
        attr_reader attribute unless method_defined?(attribute)

        # Define state query methods (e.g., pending?, active?)
        machine.states.each do |state_name|
          define_method(:"#{state_name}?") do
            send(attribute) == state_name
          end
        end

        # Define transition methods (e.g., activate!, recover!)
        machine.transitions.each do |transition_name, config|
          # Define can_X? method
          define_method(:"can_#{transition_name}?") do
            current = send(attribute)
            allowed_from = Array(config[:from])
            return false unless allowed_from.include?(current)

            # Check guard if present
            guard = config[:guard]
            return true unless guard

            if guard.is_a?(Symbol)
              send(guard)
            elsif guard.respond_to?(:call)
              instance_exec(&guard)
            else
              true
            end
          end

          # Define X! transition method
          define_method(:"#{transition_name}!") do
            unless send(:"can_#{transition_name}?")
              current = send(attribute)
              raise InvalidTransitionError.new(
                transition_name,
                current,
                config[:to],
                "Cannot transition '#{transition_name}' from '#{current}'"
              )
            end

            old_state = send(attribute)
            new_state = config[:to]

            # Call before callback if defined
            before_callback = config[:before]
            if before_callback
              if before_callback.is_a?(Symbol)
                send(before_callback, old_state, new_state)
              elsif before_callback.respond_to?(:call)
                instance_exec(old_state, new_state, &before_callback)
              end
            end

            # Perform the transition
            instance_variable_set(:"@#{attribute}", new_state)
            @state_transitions ||= []
            @state_transitions << { from: old_state, to: new_state, transition: transition_name, at: Time.now }

            # Call after callback if defined
            after_callback = config[:after]
            if after_callback
              if after_callback.is_a?(Symbol)
                send(after_callback, old_state, new_state)
              elsif after_callback.respond_to?(:call)
                instance_exec(old_state, new_state, &after_callback)
              end
            end

            new_state
          end
        end

        # Define available_transitions method
        define_method(:available_transitions) do
          machine.transitions.select { |name, _| send(:"can_#{name}?") }.keys
        end

        # Define state_history accessor
        attr_reader :state_transitions
      end

      # Get the state machine definition for an attribute.
      def state_machine_for(attribute)
        @state_machines&.[](attribute)
      end

      # Get all state machine definitions.
      def state_machines
        @state_machines || {}
      end
    end

    # Initialize the state machine attribute to its initial state.
    def initialize_state_machine(attribute)
      machine = self.class.state_machine_for(attribute)
      return unless machine

      initial = machine.initial_state
      instance_variable_set(:"@#{attribute}", initial) if initial
      @state_transitions = []
    end

    # Error raised when an invalid transition is attempted.
    class InvalidTransitionError < StandardError
      attr_reader :transition, :from_state, :to_state

      def initialize(transition, from_state, to_state, message = nil)
        @transition = transition
        @from_state = from_state
        @to_state = to_state
        super(message || "Invalid transition '#{transition}' from '#{from_state}' to '#{to_state}'")
      end
    end

    # Internal class for defining state machine structure.
    class Machine
      attr_reader :attribute, :states, :transitions, :initial_state

      def initialize(attribute)
        @attribute = attribute
        @states = []
        @transitions = {}
        @initial_state = nil
      end

      # Define a state.
      #
      # @param name [Symbol] the state name
      # @param initial [Boolean] whether this is the initial state
      def state(name, initial: false)
        name = name.to_sym
        @states << name unless @states.include?(name)
        @initial_state = name if initial
      end

      # Define a transition.
      #
      # @param name [Symbol] the transition name (becomes the method name)
      # @param from [Symbol, Array<Symbol>] allowed source state(s)
      # @param to [Symbol] target state
      # @param guard [Symbol, Proc] optional guard condition
      # @param before [Symbol, Proc] optional before callback
      # @param after [Symbol, Proc] optional after callback
      def transition(name, from:, to:, guard: nil, before: nil, after: nil)
        name = name.to_sym
        from = Array(from).map(&:to_sym)
        to = to.to_sym

        @transitions[name] = {
          from: from,
          to: to,
          guard: guard,
          before: before,
          after: after
        }
      end
    end
  end
end
