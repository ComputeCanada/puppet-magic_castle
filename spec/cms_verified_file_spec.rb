# frozen_string_literal: true

require 'puppet'
require 'tmpdir'
require_relative '../site/profile/lib/puppet/type/cms_verified_file'
require_relative '../site/profile/lib/puppet/provider/cms_verified_file/openssl'

RSpec.describe Puppet::Type.type(:cms_verified_file) do
  around do |example|
    Dir.mktmpdir do |dir|
      @dir = dir
      example.run
    end
  end

  let(:path) { File.join(@dir, 'ca.crt') }
  let(:marker) { File.join(@dir, 'default.conf') }
  let(:options) do
    { ensure: :present, source: 'http://mgmt1.example.org/ipa/config/mc-ipa-ca.p7m',
      signer: 'mgmt1', unless_exists: marker }
  end
  let(:resource) { described_class.new(path: path, **options) }
  let(:provider) { resource.provider }
  let(:key) { OpenSSL::PKey::RSA.new(2048) }
  let(:ca_key) { OpenSSL::PKey::RSA.new(2048) }
  let(:ca) { certificate('Puppet CA', ca_key, 1) }
  let(:signer) { certificate('mgmt1', key, 2, ca) }
  let(:data) { "test IPA CA\n".b }
  let(:bundle) { sign(signer) }

  def certificate(name, subject_key, serial, issuer = nil, purpose = 'clientAuth')
    cert = OpenSSL::X509::Certificate.new
    cert.version = 2
    cert.serial = serial
    cert.subject = OpenSSL::X509::Name.parse("/CN=#{name}")
    cert.issuer = issuer ? issuer.subject : cert.subject
    cert.public_key = subject_key.public_key
    cert.not_before = Time.now - 60
    cert.not_after = Time.now + 3600
    extensions = OpenSSL::X509::ExtensionFactory.new
    cert.add_extension(extensions.create_extension('basicConstraints', issuer ? 'CA:FALSE' : 'CA:TRUE', true))
    cert.add_extension(extensions.create_extension('extendedKeyUsage', purpose)) if issuer
    cert.sign(ca_key, OpenSSL::Digest::SHA256.new)
    cert
  end

  def sign(cert)
    OpenSSL::PKCS7.sign(cert, key, data, [], OpenSSL::PKCS7::BINARY).to_der
  end

  def write_crl(revoked = nil)
    crl = OpenSSL::X509::CRL.new
    crl.version = 1
    crl.issuer = ca.subject
    crl.last_update = Time.now - 60
    crl.next_update = Time.now + 3600
    if revoked
      entry = OpenSSL::X509::Revoked.new
      entry.serial = revoked.serial
      entry.time = Time.now - 30
      crl.add_revoked(entry)
    end
    crl.sign(ca_key, OpenSSL::Digest::SHA256.new)
    File.write(Puppet[:hostcrl], crl.to_pem)
  end

  before do
    Puppet.initialize_settings unless Puppet.settings.global_defaults_initialized?
    allow(Puppet).to receive(:[]).and_call_original
    allow(Puppet).to receive(:[]).with(:localcacert).and_return(File.join(@dir, 'puppet.pem'))
    allow(Puppet).to receive(:[]).with(:hostcrl).and_return(File.join(@dir, 'crl.pem'))
    File.write(Puppet[:localcacert], ca.to_pem)
    write_crl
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
    allow(provider).to receive(:download).and_return(bundle.sub('test', 'fake'))
    expect { provider.create }.to raise_error(Puppet::Error, /Invalid CMS signature/)
    expect(File.read(path)).to eq('previous')
  end

  it 'rejects another Puppet agent, revoked certificates and server-only certificates' do
    expect { provider.verify(sign(certificate('node1', key, 3, ca))) }.to raise_error(Puppet::Error, /Expected CMS signer/)
    server = certificate('mgmt1', key, 4, ca, 'serverAuth')
    expect { provider.verify(sign(server)) }.to raise_error(Puppet::Error, /Untrusted/)
    write_crl(signer)
    expect { provider.verify(bundle) }.to raise_error(Puppet::Error, /revoked/)
  end

  it 'rejects an unrelated issuer even when the signer has the expected name' do
    foreign = certificate('mgmt1', key, 5, ca)
    foreign.sign(key, OpenSSL::Digest::SHA256.new)
    expect { provider.verify(sign(foreign)) }.to raise_error(Puppet::Error, /Untrusted/)
  end

  it 'requires one signer and attached content in a DER bundle' do
    detached = OpenSSL::PKCS7.sign(signer, key, data, [], OpenSSL::PKCS7::DETACHED)
    multiple = OpenSSL::PKCS7.new(bundle)
    multiple.add_signer(multiple.signers.first)
    [detached.to_der, multiple.to_der, bundle + 'trailing bytes'].each do |encoded|
      expect { provider.verify(encoded) }.to raise_error(Puppet::Error, /attached DER CMS/)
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
    file = add.call(:cms_verified_file, path, **options, require: 'Notify[prerequisite]')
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
    statuses = apply_catalog(bundle.sub('test', 'fake'))
    expect(statuses.fetch(resource.ref).failed).to be(true)
    expect(statuses.fetch('Notify[install]').skipped).to be(true)
    expect(statuses.fetch('Notify[more work]').changed).to be(true)
    expect(File.exist?(path)).to be(false)
  end
end
