# frozen_string_literal: true

require 'openssl'
require 'tempfile'

Puppet::Type.type(:cms_signed_file).provide(:openssl) do
  desc 'Sign and verify attached CMS bundles with Ruby OpenSSL.'

  def exists?
    File.exist?(resource[:path]) || File.symlink?(resource[:path])
  end

  def current?
    path = resource[:path]
    stat = File.lstat(path)
    return false unless stat.file? && (stat.mode & 0o7777) == resource[:mode].oct

    cert = signing_certificate
    encoded = File.binread(path)
    bundle = OpenSSL::PKCS7.new(encoded)
    return false unless bundle.type == :signed && !bundle.detached? && bundle.signers.size == 1
    return false unless bundle.to_der == encoded
    return false unless bundle.certificates&.map(&:to_der) == [cert.to_der]

    # Pin the configured signer instead of trusting certificates from the bundle.
    flags = OpenSSL::PKCS7::NOINTERN | OpenSSL::PKCS7::NOVERIFY | OpenSSL::PKCS7::BINARY
    bundle.verify([cert], OpenSSL::X509::Store.new, nil, flags) &&
      bundle.data == File.binread(resource[:source])
  rescue OpenSSL::PKCS7::PKCS7Error, ArgumentError
    false
  end

  def create
    path = resource[:path]
    key = OpenSSL::PKey.read(File.binread(resource[:key]), '')
    bundle = OpenSSL::PKCS7.sign(signing_certificate, key, File.binread(resource[:source]),
                                 [], OpenSSL::PKCS7::BINARY)
    Tempfile.create('.cms-', File.dirname(path)) do |tmp|
      tmp.binmode
      tmp.write(bundle.to_der)
      tmp.flush
      tmp.chmod(resource[:mode].oct)
      File.rename(tmp.path, path)
    end
  end

  def destroy
    File.unlink(resource[:path])
  end

  def signing_certificate
    OpenSSL::X509::Certificate.new(File.binread(resource[:cert]))
  end
end
