# frozen_string_literal: true

Puppet::Type.newtype(:cms_signed_file) do
  @doc = 'Publish a DER-encoded CMS signature with its content and signer certificate on the agent.'

  ensurable do
    defaultvalues

    def retrieve
      state = super
      return state if state == :absent || resource[:ensure] == :absent

      provider.current? ? :present : :outdated
    end
  end

  newparam(:path, namevar: true) do
    desc 'Absolute destination path for the signed bundle.'
    validate { |value| raise ArgumentError, 'Expected an absolute path' unless value.start_with?('/') }
  end

  newparam(:source) { desc 'Local file to sign.' }
  newparam(:cert) { desc 'Local PEM signer certificate.' }
  newparam(:key) { desc 'Local PEM signing key.' }
  newparam(:mode) do
    desc 'Octal permissions for the published bundle.'
    defaultto '0644'
    newvalues(/\A0[0-7]{3}\z/)
  end

  validate do
    next if self[:ensure] == :absent

    [:source, :cert, :key].each do |param|
      file = self[param]
      raise ArgumentError, "#{param} must be an absolute path" unless file.is_a?(String) && file.start_with?('/')
      raise ArgumentError, "#{param} cannot be the destination" if File.expand_path(file) == File.expand_path(self[:path])
    end
  end

  autorequire(:file) do
    [File.dirname(self[:path]), self[:source], self[:cert], self[:key]].compact
  end
end
