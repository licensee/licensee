# frozen_string_literal: true

module Licensee
  module Matchers
    # Matches license identifiers in R package DESCRIPTION files.
    class Cran < Licensee::Matchers::Package
      attr_reader :file

      # While we could parse the DESCRIPTION file, prefer
      # a lenient regex for speed and security. Moar parsing moar problems.
      LICENSE_FIELD_REGEX = /^license:\s*(.+)/i
      PLUS_FILE_LICENSE_REGEX = / ?\+ ?file LICEN[CS]E$/i
      # A name followed by the version: "LGPL-3", "LGPL (>= 3)", "Apache License 2.0"
      VERSIONED_LICENSE_REGEX = /\A(.+?)(?:(?:-| (?:version )?)([\d.]+)| ?\( ?[>=]= ?([\d.]+) ?\))\z/i

      # Names and abbreviations from the license database of R, with their SPDX IDs:
      # https://svn.r-project.org/R/trunk/share/licenses/license.db
      LICENSE_CONVERSIONS = {
        'bsd_2_clause'         => 'bsd-2-clause',
        'bsd 2-clause license' => 'bsd-2-clause',
        'bsd_3_clause'         => 'bsd-3-clause',
        'bsd 3-clause license' => 'bsd-3-clause',
        'cc0'                  => 'cc0-1.0',
        'mit license'          => 'mit'
      }.freeze
      # The same for licenses with a version, which is added to the SPDX ID
      VERSIONED_LICENSE_CONVERSIONS = {
        'agpl'                              => 'agpl',
        'gnu affero general public license' => 'agpl',
        'gpl'                               => 'gpl',
        'gnu general public license'        => 'gpl',
        'lgpl'                              => 'lgpl',
        'gnu lesser general public license' => 'lgpl',
        'apache license'                    => 'apache',
        'artistic license'                  => 'artistic',
        'bsl'                               => 'bsl',
        'boost software license'            => 'bsl',
        'cc by'                             => 'cc-by',
        'cc by-sa'                          => 'cc-by-sa',
        'cecill'                            => 'cecill',
        'epl'                               => 'epl',
        'eclipse public license'            => 'epl',
        'eupl'                              => 'eupl',
        'european union public license'     => 'eupl',
        'mpl'                               => 'mpl',
        'mozilla public license'            => 'mpl'
      }.freeze

      private

      # Returns the raw license string from the `license: ` field
      # or `nil` if no license field is found
      def license_field
        return @license_field if defined? @license_field

        match = @file.content.match LICENSE_FIELD_REGEX
        @license_field = match&.[](1)&.downcase
      end

      # Returns the SPDX ID of a license declared by name and version, or `nil`
      def versioned_license(license_name)
        match = license_name.match VERSIONED_LICENSE_REGEX
        return unless match

        key = VERSIONED_LICENSE_CONVERSIONS[match[1]]
        version = match[2] || match[3]
        version = "#{version}.0" unless version.include?('.')
        "#{key}-#{version}" if key
      end

      # Normalizes the license field value to an SPDX ID
      # Rerurns `nil` if no license is found
      def license_property
        return unless license_field

        # Remove The common + file LICENSE text
        license_name = license_field.split.join(' ').sub(PLUS_FILE_LICENSE_REGEX, '')

        LICENSE_CONVERSIONS[license_name] || versioned_license(license_name) || license_name
      end
    end
  end
end
