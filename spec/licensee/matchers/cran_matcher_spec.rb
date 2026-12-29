# frozen_string_literal: true

RSpec.describe Licensee::Matchers::Cran do
  subject(:matcher) { described_class.new(file) }

  let(:mit) { Licensee::License.find('mit') }
  let(:content) { "License: MIT + file LICENSE\nPackage: test" }
  let(:file) { Licensee::ProjectFiles::LicenseFile.new(content, 'DESCRIPTION') }

  it 'stores the file' do
    expect(matcher.file).to eql(file)
  end

  it 'matches MIT' do
    expect(matcher.match).to eql(mit)
  end

  it 'is confident' do
    expect(matcher.confidence).to be(90)
  end

  {
    'MIT'                         => Licensee::License.find('mit'),
    'MIT + file LICENSE'          => Licensee::License.find('mit'),
    'GPL (>=2)'                   => Licensee::License.find('gpl-2.0'),
    'GPL( >= 2 )'                 => Licensee::License.find('gpl-2.0'),
    'GPL (>=2) + file LICENSE'    => Licensee::License.find('gpl-2.0'),
    'GPL (>=3)'                   => Licensee::License.find('gpl-3.0'),
    'GPL-2'                       => Licensee::License.find('gpl-2.0'),
    'GPL-3'                       => Licensee::License.find('gpl-3.0'),
    'GPL (>= 2.0)'                => Licensee::License.find('gpl-2.0'),
    'LGPL-2.1'                    => Licensee::License.find('lgpl-2.1'),
    'LGPL-3'                      => Licensee::License.find('lgpl-3.0'),
    'LGPL (>= 2.1)'               => Licensee::License.find('lgpl-2.1'),
    'LGPL (>= 3)'                 => Licensee::License.find('lgpl-3.0'),
    'AGPL-3'                      => Licensee::License.find('agpl-3.0'),
    'AGPL (>= 3)'                 => Licensee::License.find('agpl-3.0'),
    'Apache License 2.0'          => Licensee::License.find('apache-2.0'),
    'Apache License (== 2.0)'     => Licensee::License.find('apache-2.0'),
    'Apache License (>= 2)'       => Licensee::License.find('apache-2.0'),
    'Mozilla Public License 2.0'  => Licensee::License.find('mpl-2.0'),
    'MPL-2.0'                     => Licensee::License.find('mpl-2.0'),
    'MIT + file LICENCE'          => Licensee::License.find('mit'),
    'MIT-0'                       => Licensee::License.find('mit-0'),
    'BSD_2_clause + file LICENSE' => Licensee::License.find('bsd-2-clause'),
    'BSD_3_clause + file LICENSE' => Licensee::License.find('bsd-3-clause'),
    'CC0'                         => Licensee::License.find('cc0-1.0'),
    'CC BY 4.0'                   => Licensee::License.find('cc-by-4.0'),
    'CC BY-SA 4.0'                => Licensee::License.find('cc-by-sa-4.0'),
    'GPL'                         => Licensee::License.find('other'),
    'GPL-2 | GPL-3'               => Licensee::License.find('other'),
    'Apache License'              => Licensee::License.find('other'),
    'Foo 2.0'                     => Licensee::License.find('other'),
    'Foo'                         => Licensee::License.find('other')
  }.each do |license_declaration, license|
    context "with '#{license_declaration}' declaration" do
      let(:content) { "Package: test\nLicense: #{license_declaration}" }

      it 'matches' do
        expect(matcher.match).to eql(license)
      end
    end
  end

  context 'with no license field' do
    let(:content) { 'Package: test' }

    it 'returns nil' do
      expect(matcher.match).to be_nil
    end
  end
end
