# frozen_string_literal: true

module Stow
  module Ops
    # Represents a size variant of listing images (e.g. original, medium, thumbnail).
    #
    # Each variant has a name, dimensions, and a collection of file paths.
    # Variants can be exported as a zip archive for download.
    class Variant
      attr_reader :name, :max_width, :max_height, :files

      # @param name [Symbol, String] variant identifier (e.g. :original, :medium, :thumbnail)
      # @param max_width [Integer, nil] max pixel width for this variant (nil = no limit)
      # @param max_height [Integer, nil] max pixel height for this variant (nil = no limit)
      def initialize(name:, max_width: nil, max_height: nil)
        raise ArgumentError, "name is required" if name.nil? || name.to_s.strip.empty?

        @name = name.to_sym
        @max_width = max_width
        @max_height = max_height
        @files = []
      end

      # Add a file to this variant.
      #
      # @param path [String] path to the file
      # @return [self]
      def add_file(path)
        raise ArgumentError, "path is required" if path.nil? || path.to_s.strip.empty?

        @files << path.to_s
        self
      end

      # Generate a zip archive containing all files in this variant.
      #
      # @param output_path [String] where to write the zip file
      # @return [String] the output path of the generated zip
      # @raise [EmptyVariantError] if the variant has no files
      def to_zip(output_path)
        raise EmptyVariantError.new(@name) if @files.empty?
        raise ArgumentError, "output_path is required" if output_path.nil? || output_path.to_s.strip.empty?

        require "zip" if defined?(Zip).nil?

        ::Zip::OutputStream.open(output_path) do |zipfile|
          @files.each do |file_path|
            entry_name = File.basename(file_path)
            zipfile.put_next_entry(entry_name)
            zipfile.write(File.read(file_path))
          end
        end

        output_path
      end

      # The suggested zip filename for this variant.
      #
      # @param listing_id [String] the listing this variant belongs to
      # @return [String]
      def zip_filename(listing_id: nil)
        prefix = listing_id ? "#{listing_id}-" : ""
        "#{prefix}#{@name}.zip"
      end

      # Error raised when attempting to zip an empty variant.
      class EmptyVariantError < StandardError
        def initialize(variant_name)
          super("Cannot create zip for variant '#{variant_name}': no files have been added")
        end
      end
    end
  end
end
