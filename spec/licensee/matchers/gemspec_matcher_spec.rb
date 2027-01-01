# frozen_string_literal: true

RSpec.describe Licensee::Matchers::Gemspec do
  subject(:matcher) { described_class.new(file) }

  let(:mit) { Licensee::License.find('mit') }
  let(:content) { "s.license = 'mit'" }
  let(:file) do
    Licensee::ProjectFiles::LicenseFile.new(content, 'project.gemspec')
  end

  it 'matches' do
    expect(matcher.match).to eql(mit)
  end

  it 'has confidence' do
    expect(matcher.confidence).to be(90)
  end

  {
    'as spec.'      => "spec.license = 'mit'",
    'double quotes' => 's.license = "mit"',
    'no whitespace' => "s.license='mit'",
    'uppercase'     => "s.license = 'MIT'",
    'array'         => "s.licenses = ['mit']",
    'word array'    => 's.licenses = %w[mit]',
    'frozen'        => "s.license = 'mit'.freeze"
  }.each do |description, license_declaration|
    context "with a #{description} declaration" do
      let(:content) { license_declaration }

      it 'matches' do
        expect(matcher.match).to eql(mit)
      end
    end
  end

  context 'with no license field' do
    let(:content) { "s.foo = 'bar'" }

    it 'returns nil' do
      expect(matcher.match).to be_nil
    end
  end

  context 'with an unknown license' do
    let(:content) { "s.license = 'foo'" }

    it 'returns other' do
      expect(matcher.match).to eql(Licensee::License.find('other'))
    end
  end

  context 'with a licenses property with multiple licenses' do
    let(:content) { "s.licenses = ['mit', 'bsd-3-clause']" }

    it 'returns other' do
      expect(matcher.match).to eql(Licensee::License.find('other'))
    end
  end

  context 'with a word array licenses property with multiple licenses' do
    let(:content) { 's.licenses = %w[mit bsd-3-clause]' }

    it 'returns other' do
      expect(matcher.match).to eql(Licensee::License.find('other'))
    end
  end
end
