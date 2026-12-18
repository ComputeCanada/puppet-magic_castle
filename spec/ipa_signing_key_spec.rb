# frozen_string_literal: true

require 'puppet_pal'

RSpec.describe 'profile::ipa_signing_key' do
  let(:instances) do
    {
      'puppet2' => { 'tags' => ['puppet'], 'puppet_public_key' => 'secondary key' },
      'mgmt1' => { 'tags' => ['mgmt'], 'puppet_public_key' => 'management key' },
      'puppet1' => { 'tags' => ['puppet', 'mgmt'] },
    }
  end

  def signing_key(name)
    Puppet.initialize_settings unless Puppet.settings.global_defaults_initialized?
    Puppet::Pal.in_tmp_environment('signing_test', modulepath: [File.expand_path('../site', __dir__)], facts: {}) do |pal|
      pal.with_script_compiler { |compiler| compiler.call_function('profile::ipa_signing_key', name, instances) }
    end
  end

  it 'uses Terraform keys for separate management nodes and secondary Puppet servers' do
    expect(signing_key('mgmt1')).to eq('management key')
    expect(signing_key('puppet2')).to eq('secondary key')
  end

  it 'only reads the primary public key from the compiler' do
    path = '/etc/puppetlabs/puppet/ssl/public_keys/puppet1.pem'
    allow(Puppet::FileSystem).to receive(:exist?).and_call_original
    allow(Puppet::FileSystem).to receive(:exist?).with(path).and_return(true)
    allow(Puppet::FileSystem).to receive(:read_preserve_line_endings).and_call_original
    allow(Puppet::FileSystem).to receive(:read_preserve_line_endings).with(path).and_return('primary key')
    expect(signing_key('puppet1')).to eq('primary key')
  end

  it 'fails compilation for a missing non-primary key' do
    instances['mgmt1'].delete('puppet_public_key')
    expect { signing_key('mgmt1') }.to raise_error(/Missing Terraform Puppet public key/)
  end
end
