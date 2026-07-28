# frozen_string_literal: true

module Stow
  class Configuration
    attr_accessor :storage_path, :default_encoding

    def initialize
      @storage_path = Dir.pwd
      @default_encoding = "utf-8"
    end
  end

  class << self
    def configuration
      @configuration ||= Configuration.new
    end

    def configure
      yield(configuration)
    end

    def reset_configuration!
      @configuration = Configuration.new
    end
  end
end
