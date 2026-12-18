# frozen_string_literal: true

require 'puppet'
require 'tmpdir'
require_relative '../site/profile/lib/puppet/type/jws_verified_file'
require_relative '../site/profile/lib/puppet/provider/jws_verified_file/openssl'

RSpec.describe Puppet::Type.type(:jws_verified_file) do
  around do |example|
    Dir.mktmpdir do |dir|
      @dir = dir
      example.run
    end
  end

  let(:path) { File.join(@dir, 'ca.crt') }
  let(:marker) { File.join(@dir, 'default.conf') }
  let(:options) do
    { ensure: :present, source: 'http://mgmt1.example.org/ipa/config/mc-ipa-ca.jws',
      public_key: key.public_to_pem, unless_exists: marker }
  end
  let(:resource) { described_class.new(path: path, **options) }
  let(:provider) { resource.provider }
  let(:key) { OpenSSL::PKey::RSA.new(2048) }
  let(:data) { "test IPA CA\r\n".b }
  let(:bundle) { provider.sign(data, key.to_pem) }
  let(:tampered) { bundle.sub(Base64.urlsafe_encode64(data, padding: false), 'ZmFrZQ') }

  before do
    Puppet.initialize_settings unless Puppet.settings.global_defaults_initialized?
  end

  it 'retries an unpublished bundle and writes the verified content once' do
    attempts = 0
    expect(provider).to receive(:fetch).with(URI(options[:source])).twice do
      attempts += 1
      raise IOError, 'HTTP 404' if attempts == 1

      bundle
    end
    expect(provider).to receive(:sleep).with(10)
    File.write(path, 'stale')
    expect(provider.exists?).to be_falsey
    provider.create
    expect(File.binread(path)).to eq(data)
    expect(File.stat(path).mode & 0o777).to eq(0o600)
    expect(provider.exists?).to be(true)
  end

  it 'skips both deferral and download after enrollment, even when /run is empty' do
    File.write(marker, 'enrolled')
    expect(provider).not_to receive(:download)
    expect(resource.suitable?).to be(true)
    expect(provider.exists?).to be(true)
  end

  it 'rejects tampering and preserves the previous file' do
    File.write(path, 'previous')
    allow(provider).to receive(:download).and_return(tampered)
    expect { provider.create }.to raise_error(Puppet::Error, /Invalid IPA CA JWS signature/)
    expect(File.read(path)).to eq('previous')
  end

  it 'rejects a signature from another agent' do
    other = OpenSSL::PKey::RSA.new(2048)
    expect { provider.verify(provider.sign(data, other.to_pem)) }.to raise_error(Puppet::Error, /signature/)
  end

  it 'accepts a primary server key and preserves the exact CA bytes' do
    primary = OpenSSL::PKey::RSA.new(4096)
    file = described_class.new(**options, path: path, public_key: primary.public_to_pem)
    expect(file.provider.verify(provider.sign(data, primary.to_pem))).to eq(data)
  end

  it 'rejects malformed, padded, truncated or extended compact serialization' do
    header, payload, signature = bundle.split('.')
    [header, '', bundle + '.', bundle + '=', bundle + "\n", bundle[0...-1],
     "#{header}..#{signature}", "#{header}.#{payload}.!", "#{header}.#{payload}."].each do |bad|
      expect { provider.verify(bad) }.to raise_error(Puppet::Error)
    end
  end

  it 'rejects even correctly signed messages with another algorithm or purpose' do
    ['{"alg":"none"}', '{"alg":"RS256","typ":"other"}'].each do |header|
      input = Base64.urlsafe_encode64(header, padding: false) + '.' + bundle.split('.')[1]
      signature = Base64.urlsafe_encode64(key.sign('SHA256', input), padding: false)
      expect { provider.verify("#{input}.#{signature}") }.to raise_error(Puppet::Error, /envelope/)
    end
  end

  # Exercise the transaction graph itself since deferral depends on the scheduler.
  def apply_catalog(payload)
    catalog = Puppet::Resource::Catalog.new('enrollment-test')
    catalog.host_config = false
    add = lambda do |type, title, **params|
      item = Puppet::Type.type(type).new({ title: title, catalog: catalog }.merge(params))
      catalog.add_resource(item)
      item
    end
    add.call(:notify, 'prerequisite')
    file = add.call(:jws_verified_file, path, **options, require: 'Notify[prerequisite]')
    allow(file.provider).to receive(:download).and_return(payload)
    add.call(:notify, 'install', require: file.ref)
    add.call(:notify, 'independent')
    add.call(:notify, 'more work', require: 'Notify[independent]')
    catalog.apply.report.resource_statuses
  end

  it 'drains independent work and resumes enrollment within the same transaction' do
    statuses = apply_catalog(bundle)
    expect(statuses.keys).to eq(['Notify[prerequisite]', 'Notify[independent]', 'Notify[more work]',
                                 resource.ref, 'Notify[install]'])
    expect(statuses.values.none? { |status| status.failed || status.skipped }).to be(true)
    expect(File.binread(path)).to eq(data)
  end

  it 'blocks enrollment on verification failure without blocking independent work' do
    statuses = apply_catalog(tampered)
    expect(statuses.fetch(resource.ref).failed).to be(true)
    expect(statuses.fetch('Notify[install]').skipped).to be(true)
    expect(statuses.fetch('Notify[more work]').changed).to be(true)
    expect(File.exist?(path)).to be(false)
  end
end
