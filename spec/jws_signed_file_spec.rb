# frozen_string_literal: true

require 'puppet'
require 'json'
require 'tmpdir'
require_relative '../site/profile/lib/puppet/type/jws_signed_file'
require_relative '../site/profile/lib/puppet/provider/jws_signed_file/openssl'

RSpec.describe Puppet::Type.type(:jws_signed_file) do
  around do |example|
    Dir.mktmpdir do |dir|
      @path = File.join(dir, 'ca.jws')
      @source = File.join(dir, 'ca.crt')
      @key = File.join(dir, 'key.pem')
      example.run
    end
  end

  let(:signer) { OpenSSL::PKey::RSA.new(2048) }
  let(:resource) do
    described_class.new(path: @path, source: @source, key: @key, ensure: :present)
  end
  let(:provider) { resource.provider }

  before do
    File.binwrite(@source, "test CA\n")
    File.write(@key, signer.to_pem)
  end

  it 'publishes an attached bundle readable by the client and converges' do
    property = resource.property(:ensure)
    expect(property.retrieve).to eq(:absent)
    property.sync
    expect(property.retrieve).to eq(:present)
    expect(File.stat(@path).mode & 0o777).to eq(0o644)
    header, payload, signature = File.binread(@path).split('.')
    expect(JSON.parse(Base64.urlsafe_decode64(header))).to eq('alg' => 'RS256', 'typ' => 'mc-ipa-ca+jws')
    expect(Base64.urlsafe_decode64(payload)).to eq(File.binread(@source))
    expect(signer.public_key.verify('SHA256', Base64.urlsafe_decode64(signature), "#{header}.#{payload}")).to be(true)
  end

  it 'detects changed content, key rotation, incorrect mode and corruption' do
    provider.create
    [-> { File.write(@source, 'changed') }, -> { File.write(@key, OpenSSL::PKey::RSA.new(2048).to_pem) },
     -> { File.chmod(0o600, @path) }, -> { File.write(@path, 'invalid') }].each do |change|
      change.call
      expect(resource.property(:ensure).retrieve).to eq(:outdated)
      provider.create
      expect(provider).to be_current
    end
  end

  it 'preserves the previous bundle when signing fails' do
    provider.create
    previous = File.binread(@path)
    File.write(@key, 'invalid')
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
