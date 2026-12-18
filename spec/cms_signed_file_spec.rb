# frozen_string_literal: true

require 'puppet'
require 'open3'
require 'tmpdir'
require_relative '../site/profile/lib/puppet/type/cms_signed_file'
require_relative '../site/profile/lib/puppet/provider/cms_signed_file/openssl'

RSpec.describe Puppet::Type.type(:cms_signed_file) do
  around do |example|
    Dir.mktmpdir do |dir|
      @path = File.join(dir, 'ca.p7m')
      @source = File.join(dir, 'ca.crt')
      @key = File.join(dir, 'key.pem')
      @cert = File.join(dir, 'cert.pem')
      example.run
    end
  end

  let(:signer) { OpenSSL::PKey::RSA.new(2048) }
  let(:resource) do
    described_class.new(path: @path, source: @source, cert: @cert, key: @key, ensure: :present)
  end
  let(:provider) { resource.provider }

  def issue_certificate(serial)
    cert = OpenSSL::X509::Certificate.new
    cert.version = 2
    cert.serial = serial
    cert.subject = cert.issuer = OpenSSL::X509::Name.parse('/CN=mgmt1')
    cert.public_key = signer.public_key
    cert.not_before = Time.now - 60
    cert.not_after = Time.now + 3600
    cert.sign(signer, OpenSSL::Digest::SHA256.new)
    File.write(@cert, cert.to_pem)
  end

  before do
    File.binwrite(@source, "test CA\n")
    File.write(@key, signer.to_pem)
    issue_certificate(1)
  end

  it 'publishes an attached bundle readable by the client and converges' do
    property = resource.property(:ensure)
    expect(property.retrieve).to eq(:absent)
    property.sync
    expect(property.retrieve).to eq(:present)
    expect(File.stat(@path).mode & 0o777).to eq(0o644)
    out, err, status = Open3.capture3('openssl', 'cms', '-verify', '-binary', '-inform', 'DER',
                                      '-in', @path, '-noverify', '-signer', "#{@path}.signer")
    expect(status).to be_success, err
    expect(out).to eq(File.binread(@source))
    expect(File.read("#{@path}.signer")).to eq(File.read(@cert))
  end

  it 'accepts a DER bundle published by the previous OpenSSL command' do
    _, err, status = Open3.capture3('openssl', 'cms', '-sign', '-binary', '-nodetach',
                                   '-outform', 'DER', '-signer', @cert, '-inkey', @key,
                                   '-in', @source, '-out', @path)
    expect(status).to be_success, err
    File.chmod(0o644, @path)
    expect(provider).to be_current
  end

  it 'detects changed content, certificate renewal, incorrect mode and corruption' do
    provider.create
    [-> { File.write(@source, 'changed') }, -> { issue_certificate(2) },
     -> { File.chmod(0o600, @path) }, -> { File.write(@path, 'invalid') },
     -> { File.binwrite(@path, File.binread(@path).sub('changed', 'altered')) }].each do |change|
      change.call
      expect(resource.property(:ensure).retrieve).to eq(:outdated)
      provider.create
      expect(provider).to be_current
    end
  end

  it 'preserves the previous bundle when signing fails' do
    provider.create
    previous = File.binread(@path)
    File.write(@key, OpenSSL::PKey::RSA.new(2048).to_pem)
    expect { provider.create }.to raise_error(OpenSSL::OpenSSLError)
    expect(File.binread(@path)).to eq(previous)
  end

  it 'removes a corrupt bundle without needing signing credentials' do
    File.write(@path, 'invalid')
    absent = described_class.new(path: @path, ensure: :absent)
    expect(absent.property(:ensure).retrieve).to eq(:present)
    absent.property(:ensure).sync
    expect(File.exist?(@path)).to be(false)
  end
end
