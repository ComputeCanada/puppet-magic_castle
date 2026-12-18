# frozen_string_literal: true

require 'net/http'
require 'openssl'
require 'tempfile'
require 'timeout'

Puppet::Type.type(:cms_verified_file).provide(:openssl) do
  desc 'Authenticate CMS content with the local Puppet CA and revocation list.'

  def exists?
    path = resource[:path]
    return File.exist?(path) || File.symlink?(path) if resource[:ensure] == :absent
    return true if resource.skip_download?

    File.file?(path) && !File.symlink?(path) && File.binread(path) == content &&
      (File.stat(path).mode & 0o7777) == 0o600
  end

  def create
    data = content
    path = resource[:path]
    Tempfile.create('.cms-', File.dirname(path)) do |tmp|
      tmp.binmode
      tmp.write(data)
      tmp.flush
      File.rename(tmp.path, path)
    end
  end

  def destroy
    File.unlink(resource[:path])
  end

  def content
    @content ||= verify(download)
  end

  def download
    url = URI.parse(resource[:source])
    last_error = nil
    Timeout.timeout(resource[:timeout]) do
      loop do
        return Timeout.timeout(10) { fetch(url) }
      rescue Timeout::Error, SocketError, SystemCallError, IOError, Net::HTTPBadResponse => e
        last_error = e.message
        sleep 10
      end
    end
  rescue Timeout::Error
    raise Puppet::Error, "Timed out waiting for #{url}: #{last_error}"
  end

  def fetch(url)
    # Bypass proxies and never follow redirects. Bound the body even for chunked responses.
    http = Net::HTTP.new(url.host, url.port, nil)
    http.max_retries = 0
    data = ''.b
    request = Net::HTTP::Get.new(url, 'Accept-Encoding' => 'identity')
    http.request(request) do |response|
      raise IOError, "HTTP #{response.code}" unless response.is_a?(Net::HTTPOK)

      response.read_body do |chunk|
        raise Puppet::Error, 'CMS bundle exceeds 1 MiB' if data.bytesize + chunk.bytesize > 1_048_576

        data << chunk
      end
    end
    data
  end

  def verify(encoded)
    bundle = OpenSSL::PKCS7.new(encoded)
    unless bundle.type == :signed && !bundle.detached? && bundle.to_der == encoded &&
           bundle.signers.size == 1 && bundle.certificates&.size == 1
      raise Puppet::Error, 'Expected an attached DER CMS bundle with exactly one signer certificate'
    end

    cert = bundle.certificates.first
    unless cert.subject.to_a.map { |key, value, _| [key, value] } == [['CN', resource[:signer]]]
      raise Puppet::Error, "Expected CMS signer CN=#{resource[:signer]}"
    end

    # Verify the signer for TLS client use separately from the S/MIME defaults
    # of PKCS7.verify. Never trust a CA supplied in the HTTP response.
    store = OpenSSL::X509::Store.new
    store.add_file(Puppet[:localcacert])
    store.add_file(Puppet[:hostcrl])
    store.flags = OpenSSL::X509::V_FLAG_CRL_CHECK
    store.purpose = OpenSSL::X509::PURPOSE_SSL_CLIENT
    raise Puppet::Error, "Untrusted CMS signer: #{store.error_string}" unless store.verify(cert)

    flags = OpenSSL::PKCS7::NOINTERN | OpenSSL::PKCS7::NOVERIFY | OpenSSL::PKCS7::BINARY
    raise Puppet::Error, 'Invalid CMS signature' unless bundle.verify([cert], store, nil, flags)

    bundle.data
  end
end
