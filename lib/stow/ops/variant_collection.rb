# frozen_string_literal: true

module Stow
  module Ops
    # Manages a collection of image variants for a listing.
    #
    # Provides convenience methods for adding predefined variants and
    # generating zip downloads of each variant individually.
    #
    # @example
    #   variants = VariantCollection.new(listing_id: "lst_abc123")
    #   variants.add(:original)
    #   variants.add(:medium, max_width: 800, max_height: 600)
    #   variants.add(:thumbnail, max_width: 200, max_height: 200)
    #
    #   variants[:original].add_file("/photos/img1.jpg")
    #   variants[:medium].add_file("/photos/img1_medium.jpg")
    #
    #   zip_paths = variants.download_all_zips(output_dir: "/tmp/downloads")
    #
    class VariantCollection
      include Enumerable

      attr_reader :listing_id

      # @param listing_id [String, nil] the listing these variants belong to
      def initialize(listing_id: nil)
        @listing_id = listing_id
        @variants = {}
      end

      # Add a variant to the collection.
      #
      # @param name [Symbol, String] variant name
      # @param max_width [Integer, nil] max pixel width
      # @param max_height [Integer, nil] max pixel height
      # @return [Variant] the created variant
      def add(name, max_width: nil, max_height: nil)
        variant = Variant.new(name: name, max_width: max_width, max_height: max_height)
        @variants[variant.name] = variant
        variant
      end

      # Get a variant by name.
      #
      # @param name [Symbol, String] variant name
      # @return [Variant, nil]
      def [](name)
        @variants[name.to_sym]
      end

      # Iterate over all variants.
      def each(&block)
        @variants.values.each(&block)
      end

      # Number of variants in the collection.
      #
      # @return [Integer]
      def size
        @variants.size
      end

      # Variant names in the collection.
      #
      # @return [Array<Symbol>]
      def variant_names
        @variants.keys
      end

      # Generate zip files for all non-empty variants.
      #
      # @param output_dir [String] directory where zip files will be written
      # @return [Hash<Symbol, String>] map of variant name to zip file path
      def download_all_zips(output_dir:)
        raise ArgumentError, "output_dir is required" if output_dir.nil? || output_dir.to_s.strip.empty?

        results = {}

        @variants.each do |name, variant|
          next if variant.files.empty?

          zip_path = File.join(output_dir, variant.zip_filename(listing_id: @listing_id))
          variant.to_zip(zip_path)
          results[name] = zip_path
        end

        results
      end

      # Generate a zip for a single variant by name.
      #
      # @param name [Symbol, String] variant name
      # @param output_dir [String] directory where the zip file will be written
      # @return [String] path to the generated zip file
      # @raise [ArgumentError] if variant not found
      def download_zip(name:, output_dir:)
        variant = self[name]
        raise ArgumentError, "Variant '#{name}' not found" if variant.nil?

        zip_path = File.join(output_dir, variant.zip_filename(listing_id: @listing_id))
        variant.to_zip(zip_path)
        zip_path
      end
    end
  end
end
