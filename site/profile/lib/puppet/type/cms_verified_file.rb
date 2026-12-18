# frozen_string_literal: true

require 'uri'

Puppet::Type.newtype(:cms_verified_file) do
  @doc = 'Fetch an attached CMS bundle and install only content signed by the expected Puppet identity.'

  ensurable

  newparam(:path, namevar: true) do
    desc 'Absolute path for the verified content.'
    validate { |value| raise ArgumentError, 'Expected an absolute path' unless value.start_with?('/') }
  end

  newparam(:source) do
    desc 'HTTP URL of the DER-encoded CMS bundle.'
    validate do |value|
      url = URI.parse(value)
      raise ArgumentError, 'Expected an HTTP URL' unless url.scheme == 'http' && url.host && !url.userinfo
    end
  end

  newparam(:signer) { desc 'Expected Puppet certname of the sole signer.' }

  newparam(:unless_exists) do
    desc 'Skip provisioning when this local file already exists.'
    validate { |value| raise ArgumentError, 'Expected an absolute path' unless value.start_with?('/') }
  end

  newparam(:timeout) do
    desc 'Maximum seconds to wait for publication.'
    defaultto 1200
    munge { |value| Integer(value) }
    validate { |value| raise ArgumentError, 'Expected a positive timeout' unless Integer(value).positive? }
  end

  validate do
    next if self[:ensure] == :absent

    raise ArgumentError, 'A source and signer are required' unless self[:source] && !self[:signer].to_s.empty?
  end

  # The transaction graph retries unsuitable resources after draining its ready
  # queue. Yield just once, then let the provider handle any remaining wait.
  def suitable?
    return super if @yielded || self[:ensure] == :absent || skip_download?

    @yielded = true
    false
  end

  def skip_download?
    self[:unless_exists] && File.file?(self[:unless_exists])
  end
end
