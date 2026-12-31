# frozen_string_literal: true

require 'nokogiri'

module Licensee
  module ContentHelper
    # Mixin providing content normalization and stripping routines.
    module NormalizationMethods
      # Content with the title and version removed
      # The first time should normally be the attribution line
      # Used to dry up `content_normalized` but we need the case sensitive
      # content with attribution first to detect attribuion in LicenseFile
      def content_without_title_and_version
        @content_without_title_and_version ||= begin
          @_content = nil
          ops = %i[html html_comment hrs comments markdown_headings link_markup title version]
          ops.each { |op| strip(op) }
          _content
        end
      end

      def content_normalized(wrap: nil)
        @content_normalized ||= normalize_content
        wrap ? Licensee::ContentHelper.wrap(@content_normalized, wrap) : @content_normalized
      end

      def normalize_content
        @_content = content_without_title_and_version.downcase
        (%i[html_entities] + ContentHelper::NORMALIZATIONS.keys + %i[spelling span_markup bullets bsd_attribution]).each { |op| normalize(op) }
        ContentHelper::STRIP_METHODS.each { |op| strip(op) }
        _content
      end

      private

      def strip(regex_or_sym)
        return unless _content

        if regex_or_sym.is_a?(Symbol)
          normalize(ContentHelper::REGEXES[:cjk_lines], '') if regex_or_sym == :whitespace
          meth = "strip_#{regex_or_sym}"
          return send(meth) if respond_to?(meth, true)

          regex_or_sym = ContentHelper::REGEXES.fetch(regex_or_sym) do
            raise ArgumentError, "#{regex_or_sym} is an invalid regex reference"
          end
        end

        @_content = _content.gsub(regex_or_sym, ' ').squeeze(' ').strip
      end

      def strip_title
        strip(ContentHelper.title_regex) while _content =~ ContentHelper.title_regex
      end

      def strip_borders
        normalize(ContentHelper::REGEXES[:border_markup], '\\1')
      end

      def strip_comments
        lines = _content.split("\n")
        return if lines.one?
        return unless lines.all? { |line| line =~ ContentHelper::REGEXES[:comment_markup] }

        strip(:comment_markup)
      end

      def strip_copyright
        copyright_notice_regex = Matchers::Copyright::MAIN_LINE_REGEX
        copyright_regex = Regexp.union(Matchers::Copyright::REGEX, ContentHelper::REGEXES[:all_rights_reserved])
        # Strip opening paragraph only when "All rights reserved." is present — confirms attribution, not license text.
        strip(/\A.*?(?=\n\n)/m) if (p = _content[/\A.*?(?=\n\n)/m]) &&
                                   p =~ copyright_notice_regex && /all rights reserved/i.match?(p)
        # Strip any remaining copyright lines (e.g. when no blank line is present)
        strip(copyright_regex) while _content =~ copyright_regex
      end

      def strip_cc0_optional
        return unless _content.include? 'associating cc0'

        strip(ContentHelper::REGEXES[:cc_legal_code])
        strip(ContentHelper::REGEXES[:cc0_info])
        strip(ContentHelper::REGEXES[:cc0_disclaimer])
      end

      def strip_cc_optional
        return unless _content.include? 'creative commons'

        strip(ContentHelper::REGEXES[:cc_dedication])
        strip(ContentHelper::REGEXES[:cc_wiki])
        strip(ContentHelper::REGEXES[:cc_preamble]) if _content.include? 'creative commons corporation'
        strip(ContentHelper::REGEXES[:cc_notice]) if _content.include? 'creative commons is not a party'
      end

      def strip_unlicense_optional
        return unless _content.include? 'unlicense'

        strip(ContentHelper::REGEXES[:unlicense_info])
      end

      def strip_end_of_terms
        body, _partition, _instructions = _content.partition(ContentHelper::END_OF_TERMS_REGEX)
        @_content = body
      end

      def normalize_span_markup
        normalize(ContentHelper::REGEXES[:span_markup], '\\1')
      end

      def strip_link_markup
        normalize(ContentHelper::REGEXES[:link_markup], '\\1')
      end

      def strip_html
        return unless respond_to?(:filename) && filename
        return unless /\.html?/i.match?(File.extname(filename))

        require 'reverse_markdown'
        @_content = ReverseMarkdown.convert(_content, unknown_tags: :bypass)
      end

      def normalize(from_or_key, to = nil)
        operation = { from: from_or_key, to: to } if to
        operation ||= ContentHelper::NORMALIZATIONS[from_or_key]

        if operation
          @_content = _content.gsub operation[:from], operation[:to]
        elsif respond_to?(:"normalize_#{from_or_key}", true)
          send(:"normalize_#{from_or_key}")
        else
          raise ArgumentError, "#{from_or_key} is an invalid normalization"
        end
      end

      def normalize_html_entities
        return unless _content.include?('&')

        @_content = _content.gsub(ContentHelper::HTML_ENTITY_REGEX) { |entity| Nokogiri::HTML.fragment(entity).text }
      end

      def normalize_spelling
        # Use flexible whitespace between words so that line-wrapped content
        # (e.g. "copyright\nowner") is still normalized correctly.
        ContentHelper::VARIETAL_WORDS.each do |phrase, replacement|
          pattern = phrase.split.map { |w| Regexp.escape(w) }.join('\s+')
          @_content = _content.gsub(/\b#{pattern}\b/, replacement)
        end
      end

      def normalize_bullets
        normalize(ContentHelper::REGEXES[:bullet], "\n\n- ")
        normalize(/\)\s+\(/, ')(')
      end

      def normalize_bsd_attribution
        return unless /\bredistribution\s+and\s+use\s+in\s+source\s+and\s+binary\s+forms\b/.match?(_content)
        return if /\ball\s+advertising\s+materials\s+mentioning\s+features\s+or\s+use\b/.match?(_content)

        ContentHelper::BSD_ATTR_PATTERNS.each { |pat, rep| @_content = _content.gsub(pat, rep) }
      end
    end
  end
end
