# frozen_string_literal: true

class ContentHelperTestHelper
  include Licensee::ContentHelper

  attr_accessor :content, :data

  def initialize(content = nil, data = {})
    @content = content
    @data = data
  end

  def filename
    @data[:filename]
  end
end

RSpec.describe Licensee::ContentHelper do
  subject(:helper) { ContentHelperTestHelper.new(content, filename: filename, spdx_id: spdx_id) }

  let(:content) do
    <<-LICENSE.gsub(/^\s*/, '')
  # The MIT License
	=================

	Copyright 2016 Ben Balter
	*************************

  All rights reserved.

  The made
  * * * *
  up  license.

  This license provided 'as is'. Please respect the contributors' wishes when
  implementing the license's "software".
  -----------
    LICENSE
  end

  def filename = 'license.md'
  def spdx_id = 'MIT'

  def mit = Licensee::License.find('mit')
  def normalized_content = helper.content_normalized

  def expected_wordset
    Set.new(
      %w[
        the made up license this provided as is' please respect
        contributors' wishes when implementing license's software
      ]
    )
  end

  def expected_bigrams
    Set.new(
      [
        'the made', 'made up', 'up license', 'license this', 'this license',
        'license provided', 'provided as', 'as is\'', 'is\' please', 'please respect',
        'respect the', 'the contributors\'', 'contributors\' wishes', 'wishes when',
        'when implementing', 'implementing the', 'the license\'s', 'license\'s software'
      ]
    )
  end

  it 'creates the wordset' do
    expect(helper.wordset).to eql(expected_wordset)
  end

  it 'creates bigrams' do
    expect(helper.bigrams).to eql(expected_bigrams)
  end

  context 'with text in multiple scripts' do
    let(:content) { "permission\u8BB8\u53EF\u3059\u308B\u30BD\u30FC\u30B9 granted caf\u00E9 \uD55C\uAD6D\uC5B4" }

    it 'tokenizes Han and kana characters individually and other scripts as words' do
      expect(helper.wordset.to_a).to eq(
        %W[permission \u8BB8 \u53EF \u3059 \u308B \u30BD \u30FC \u30B9 granted caf\u00E9 \uD55C\uAD6D\uC5B4]
      )
    end

    it 'compares adjacent Han characters as bigrams' do
      expect(helper.bigrams).to include("\u8BB8 \u53EF")
    end
  end

  context 'with filled-in BSD-4-Clause attribution' do
    let(:content) do
      Licensee::License.find('bsd-4-clause').content
                       .gsub('advertising materials', "advertising\nmaterials")
                       .gsub(/\bCOPYRIGHT HOLDER\b/, 'Example Research Group')
    end

    it 'preserves both disclaimer subjects despite line wrapping' do
      expect(normalized_content).to include(
        "provided by example research group 'as is'",
        'in no event shall example research group be liable'
      )
    end
  end

  it 'returns empty set for content with fewer than two words' do
    single_word = ContentHelperTestHelper.new('word', filename: 'LICENSE')
    expect(single_word.bigrams).to eql(Set.new)
  end

  it 'calculates bigram_similarity for exact content' do
    expect(mit.bigram_similarity(mit)).to eq(100.0)
  end

  it 'calculates bigram_similarity near zero for scrambled wordset' do
    # All unique words from MIT sorted alphabetically: same wordset, different order.
    sorted_words = mit.content_normalized.scan(%r{(?:[\w/-](?:'s|(?<=s)')?)+}).uniq.sort
    scrambled = ContentHelperTestHelper.new(sorted_words.join(' '), filename: 'LICENSE')
    expect(mit.bigram_similarity(scrambled)).to be < 5.0
  end

  it 'knows the length' do
    expect(helper.length).to be(135)
  end

  it 'knows the length delta' do
    expect([helper.length_delta(mit), helper.length_delta(helper)]).to eql([885, 0])
  end

  it 'knows the similarity' do
    expect([mit.similarity(helper).round, mit.similarity(mit)]).to eql([4, 100.0])
  end

  it 'calculates simple delta for similarity' do
    expect(helper.similarity(mit)).to be_within(1).of(3)
  end

  it 'calculates the hash' do
    content_hash = '9b4bed43726cf39e17b11c2942f37be232f5709a'
    expect(helper.content_hash).to eql(content_hash)
  end

  it 'wraps' do
    content = described_class.wrap(mit.content, 40)
    lines = content.split("\n")
    expect(lines.first.length).to be <= 40
  end

  it 'formats percents' do
    percent = described_class.format_percent(12.3456789)
    expect(percent).to eql('12.35%')
  end

  describe '#strip' do
    {
      version:             "The MIT License\nVersion 1.0\nfoo",
      hrs:                 "The MIT License\n=====\n-----\n*******\nfoo",
      markdown_headings:   "# The MIT License\n\nfoo",
      whitespace:          "The MIT License\n\n   foo  ",
      all_rights_reserved: "Copyright 2016 Ben Balter\n\nfoo",
      urls:                "https://example.com\nfoo",
      developed_by:        "Developed By: Ben Balter\n\nFoo",
      borders:             '*   Foo    *',
      title:               "The MIT License\nfoo",
      copyright:           "The MIT License\nCopyright 2018 Ben Balter\nFoo",
      copyright_bullet:    "The MIT License\n* Copyright 2018 Ben Balter\nFoo",
      copyright_italic:    "The MIT License\n_Copyright 2018 Ben Balter_\nFoo",
      end_of_terms:        "Foo\nend of terms and conditions\nbar",
      end_of_terms_hashes: "Foo\n# end of terms and conditions ####\nbar",
      block_markup:        '> Foo',
      link_markup:         '[Foo](http://exmaple.com)',
      comment_markup:      "/*\n* The MIT License\n* Foo\n*/",
      html_comment:        "<!-- auto-generated\ncomment -->\nFoo",
      copyright_title:     "Copyright 2019 Ben Balter\nMIT License\nFoo"
    }.each do |field, fixture|
      describe "#strip_#{field}" do
        let(:content) { fixture }

        it "strips #{field}" do
          expect(normalized_content).to eql('foo')
        end
      end
    end

    context 'when stripping span markup' do
      let(:content) { '_foo_ *foo* **foo** ~foo~' }

      it 'strips span markup' do
        expect(normalized_content).to eql('foo foo foo foo')
      end
    end

    context 'when stripping HTML' do
      let(:content) { '<ul><li>foo</li></ul>' }
      let(:filename) { 'license.html' }

      it 'strips HTML' do
        expect(normalized_content).to eql('- foo')
      end
    end
  end

  context 'with the integration fixture' do
    it 'strips copyright' do
      expect(normalized_content).not_to match(/Copyright|Ben Balter/)
    end

    it 'downcases' do
      expect(normalized_content).to match(/\bthe\b/)
    end

    it 'strips HRs' do
      expect(normalized_content).not_to match(/---|===|\*\*\*|\* \*/)
    end

    it 'squeezes whitespace' do
      expect(normalized_content).not_to match '  '
    end

    it 'strips whitespace' do
      expect(normalized_content).not_to match(/\n|\t/)
    end

    it 'strips markdown headings' do
      expect(normalized_content).not_to match('#')
    end

    it 'strips all rights reserved' do
      expect(normalized_content).not_to match(/all rights reserved/i)
    end

    it 'strips markup' do
      expect(normalized_content).not_to match(/[*=_-]+/)
    end

    it 'normalizes quotes' do
      expect(normalized_content).not_to match('"as is"')
    end

    it 'preserves possessives' do
      expect(normalized_content.scan(/contributors'|license's/)).to contain_exactly("contributors'", "license's")
    end

    it 'strips the title' do
      expect(normalized_content).not_to match('MIT')
    end

    it 'normalize the content' do
      expected = +"the made up license. this license provided 'as is'. "
      expected << "please respect the contributors' wishes when implementing "
      expected << "the license's 'software'."
      expect(normalized_content).to eql(expected)
    end
  end

  context 'when normalizing' do
    context 'with line-wrapped Chinese and Japanese text' do
      let(:content) { "\u8BB8 \t\r\n  \u53EF\u3001\n\u30BD\u30FC\n\u30B9 permission\ngranted" }

      it 'joins East Asian line breaks but retains English word boundaries' do
        expect(normalized_content).to eq("\u8BB8\u53EF\u3001\u30BD\u30FC\u30B9 permission granted")
      end
    end

    %W[\u5F20\u4E09 \u30BF\u30CA\u30AB].each do |name|
      context "with a copyright notice ending in #{name}" do
        let(:prose) { "\u672C\u8F6F\u4EF6\u53EF\u4EE5\u81EA\u7531\u4F7F\u7528\u3002" }
        let(:content) { "Copyright (c) 2026 #{name}\n#{prose}" }

        it 'retains the CJK license prose on the next line' do
          expect(normalized_content).to eq(prose)
        end
      end
    end

    context 'with CJK line breaks next to quotation marks' do
      let(:content) { "\u8BB8\u53EF\u201C\n\u8F6F\u4EF6\u201D\n\u4F7F\u7528" }

      it 'joins lines after quote normalization' do
        expect(normalized_content).to eq("\u8BB8\u53EF'\u8F6F\u4EF6'\u4F7F\u7528")
      end
    end

    context 'with spaces in Chinese and Korean text' do
      let(:content) { "\u8BB8 \u53EF \uD55C\uAD6D\n\uC5B4" }

      it 'preserves explicit spaces and Korean word boundaries' do
        expect(normalized_content).to eq("\u8BB8 \u53EF \uD55C\uAD6D \uC5B4")
      end
    end

    context 'when normalizing http to https' do
      let(:content) { 'http://example.com' }

      it 'normalized URL protocals' do
        expect(helper.content_normalized).to eql('https://example.com')
      end
    end

    context 'when normalizing ampersands' do
      let(:content) { 'Foo & Bar' }

      it 'normalized ampersands' do
        expect(helper.content_normalized).to eql('foo and bar')
      end
    end

    context 'when normalizing HTML entities' do
      let(:content) { 'Foo &amp; Bar &copy; 2026 &mdash; &quot;baz&quot; &lt;qux&gt; &#169; &#xA9;' }

      it 'decodes HTML entities before other normalizations' do
        expect(helper.content_normalized).to eql("foo and bar © 2026 - 'baz' <qux> © ©")
      end
    end

    context 'when normalizing lists' do
      let(:content) { "1. Foo\n * Bar" }

      it 'normalizes lists' do
        expect(helper.content_normalized).to eql('- foo - bar')
      end
    end

    context 'when normalizing lists with formatting bullets' do
      let(:content) { "- **(a)** Foo\n * b) Bar" }

      it 'normalizes lists' do
        expect(helper.content_normalized).to eql('- foo - bar')
      end
    end

    context 'when normalizing dashes' do
      let(:content) { 'Foo-Bar—–baz-buzz' }

      it 'normalizes dashes' do
        expect(helper.content_normalized).to eql('foo-bar-baz-buzz')
      end
    end

    context 'when normalizing hyphenated across lines' do
      let(:content) { "cc-\nlicensed" }

      it 'normalized hyphenated across lines' do
        expect(helper.content_normalized).to eql('cc-licensed')
      end
    end

    context 'when normalizing quotes' do
      let(:content) { "`a` 'b' \"c\" ‘d’ “e”" }

      it 'normalizes quotes' do
        expect(helper.content_normalized).to eql("'a' 'b' 'c' 'd' 'e'")
      end
    end

    it 'strips formatting from the MPL' do
      license = Licensee::License.find('mpl-2.0')
      expect(license.content_normalized).not_to include('* *')
    end

    it 'normalizes http: to https:' do
      license = Licensee::License.find('ofl-1.1')
      expect([license.content.include?('http:'), license.content_normalized.include?('http:')]).to eql([true, false])
    end

    it 'wraps' do
      lines = mit.content_normalized(wrap: 40).split("\n")
      expect(lines.first.length).to be <= 40
    end

    context 'when normalizing spelling' do
      let(:content) { 'licence' }

      it 'normalizes' do
        expect(helper.content_normalized).to eql('license')
      end
    end

    context 'when normalizing wilful to willful' do
      let(:content) { 'wilful misconduct' }

      it 'normalizes wilful to willful' do
        expect(helper.content_normalized).to eql('willful misconduct')
      end
    end

    Licensee::License.all(hidden: true).each do |license|
      context "with the #{license.name} license" do
        let(:stripped_content) { helper.content_without_title_and_version }

        it 'strips the title' do
          regex = /\A#{license.name_without_version}/i
          expect([stripped_content, license.content_normalized].map { |s| s.match?(regex) }).to eql([false, false])
        end

        it 'strips the version' do
          version_matches = [license.content_normalized, stripped_content].map { |s| s.match?(/\Aversion/i) }
          expect(version_matches).to eql([false, false])
        end

        it 'strips all rights reserved' do
          regex = /all rights reserved/i
          expect(license.content_normalized).not_to match(regex)
        end

        it 'strips the copyright' do
          expect(license.content_normalized).not_to match(/\Acopyright/i)
        end

        it 'strips the implementation instructions' do
          end_terms_regex = /END OF TERMS AND CONDITIONS/i
          normalized = license.content_normalized
          expect(normalized.match?(end_terms_regex) || normalized.match?(/How to apply/i)).to be(false)
        end
      end
    end

    context 'with a title in parenthesis' do
      let(:content) { "(The MIT License)\n\nfoo" }

      it 'strips the title' do
        expect(normalized_content).to eql('foo')
      end
    end

    context 'with multiple copyrights' do
      let(:content) { "Copyright 2016 Ben Balter\nCopyright 2017 Bob\nFoo" }

      it 'strips multiple copyrights' do
        expect(normalized_content).to eql('foo')
      end
    end

    context 'with indented copyright continuation lines' do
      let(:content) do
        "Copyright (c) 2015 iXsystems, Inc.\n              " \
          "2015-2017 Jakub Klama\n              " \
          "2015-2019 William Grzybowski\n" \
          'Foo'
      end

      it 'strips indented continuation lines' do
        expect(normalized_content).to eql('foo')
      end
    end

    context 'with a multi-line copyright holder name followed by All rights reserved' do
      let(:content) do
        "Copyright (c) 2020 by Corporation Name and\n" \
          "its Subsidiaries (see AUTHORS).\n" \
          "All rights reserved.\n\n" \
          'Foo'
      end

      it 'strips the wrapped copyright holder continuation and all rights reserved' do
        expect(normalized_content).to eql('foo')
      end
    end

    context 'with a multi-line copyright holder name without All rights reserved' do
      let(:content) do
        "Copyright (c) 2020 by Corporation Name and\n" \
          "its Subsidiaries (see AUTHORS).\n\n" \
          'Foo'
      end

      it 'leaves the ambiguous continuation' do
        expect(normalized_content).to include('subsidiaries')
      end

      it 'strips the copyright notice line' do
        expect(normalized_content).not_to include('copyright (c) 2020 by corporation name and')
      end
    end
  end

  context 'with complex Markdown copyright notices' do
    {
      'multiple Markdown bullet holders' => <<~NOTICE,
        Unless stated otherwise all works are:

        -   Copyright &copy; 2011-2012,2015+ [Benjamin Lupton](https://balupton.com)
        -   Copyright &copy; 2013-2015 [Bevry Pty Ltd](https://bevry.me)
      NOTICE
      'HTML list holders'                => <<~NOTICE,
        <ul><li>Copyright &copy; 2012+ <a href="http://bevry.me">Bevry Pty Ltd</a></li>
        <li>Copyright &copy; 2011 <a href="https://balupton.com">Benjamin Lupton</a></li></ul>
      NOTICE
      'line breaks with contact details' => <<~NOTICE
        Copyright &copy; 2012+ Bevry Pty Ltd <us@bevry.me> (http://bevry.me)
        <br/>Copyright &copy; 2011 Benjamin Lupton <b@lupton.cc> (http://balupton.com)
      NOTICE
    }.each do |label, notice|
      context "with #{label}" do
        let(:content) { "#{notice}\nThe made up license." }

        it 'decodes the copyright HTML entity' do
          expect(normalized_content).to include('copyright ©')
        end

        it 'does not leave an ampersand token behind' do
          expect(normalized_content).not_to include('andcopy')
        end
      end
    end
  end

  context 'when matching title regex' do
    let(:license) { Licensee::License.find('gpl-3.0') }

    %i[key title nickname name_without_version].each do |variation|
      context "when matching a license #{variation}" do
        let(:license_variation) { license.public_send(variation) }

        it 'matches' do
          expect(license_variation).to match(described_class.title_regex)
        end

        it 'matches preceded by the' do
          text = "The #{license_variation} license"
          expect(text).to match(described_class.title_regex)
        end

        it 'matches with parens' do
          text = "(#{license_variation})"
          expect(text).to match(described_class.title_regex)
        end

        it 'matches with parens and a preceding the' do
          text = "(the #{license_variation} license)"
          expect(text).to match(described_class.title_regex)
        end

        it 'matches with whitespace' do
          text = "     the #{license_variation} license"
          expect(text).to match(described_class.title_regex)
        end

        it 'escapes' do
          expect(described_class.title_regex.match?('gpl-3 0')).to be(false)
        end

        it 'does not match in the middle of a string' do
          text = "The project is not licensed under the #{license_variation} license"
          expect(text).not_to match(described_class.title_regex)
        end
      end
    end
  end

  context 'when metaprogramming' do
    it 'raises on invalid normalization' do
      expect { helper.send(:normalize, :foo) }.to raise_error(ArgumentError)
    end

    it 'raises on invalid strip' do
      expect { helper.send(:strip, :foo) }.to raise_error(ArgumentError)
    end

    it 'backwards compatibalizes regexes' do
      expect(described_class::WHITESPACE_REGEX).to eql(/\s+/)
    end
  end
end
