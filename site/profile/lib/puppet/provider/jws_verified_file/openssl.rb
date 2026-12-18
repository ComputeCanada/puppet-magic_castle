# frozen_string_literal: true

require 'net/http'
require_relative '../../../puppet_x/profile/ipa_ca_jws'
require 'tempfile'
require 'timeout'

Puppet::Type.type(:jws_verified_file).provide(:openssl) do
  include PuppetX::Profile::IpaCaJws

  desc 'Process compact RS256 signatures for the FreeIPA CA.'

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
        raise Puppet::Error, 'JWS bundle exceeds 1 MiB' if data.bytesize + chunk.bytesize > 1_048_576

        data << chunk
      end
    end
    data
  end

  def verify(encoded)
    verify_jws(encoded, resource[:public_key])
  end
end
