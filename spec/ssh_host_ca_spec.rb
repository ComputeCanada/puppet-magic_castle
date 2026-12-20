# frozen_string_literal: true

require 'puppet_pal'
require 'yaml'
require_relative '../site/profile/lib/puppet_x/profile/ssh_host_ca'

RSpec.describe 'profile::ssh::hostbased_auth::server' do
  def shosts(tags = nil)
    Puppet.initialize_settings unless Puppet.settings.global_defaults_initialized?
    Puppet::Pal.in_tmp_environment('netgroup_test', modulepath: [File.expand_path('../site', __dir__)], facts: {}) do |pal|
      pal.with_catalog_compiler do |compiler|
        compiler.evaluate_string(<<~PUPPET)
          define sshd_config($ensure, $value) {}
          define selinux::boolean() {}
          service { 'sshd': ensure => running }
          class { 'profile::ssh::hostbased_auth::server':
            #{tags.nil? ? '' : "shosts_tags => #{tags.inspect},"}
          }
        PUPPET
        compiler.compile_additions
        file = compiler.catalog_data_hash['resources'].find { |r| r['title'] == '/etc/ssh/shosts.equiv' }
        file['parameters']['content']
      end
    end
  end

  it 'uses the default netgroups without a Terraform inventory' do
    expect(shosts).to eq("+@login\n+@node\n")
  end

  it 'matches the lowercase FreeIPA group names for custom tags' do
    expect(shosts(%w[GPU batch-2])).to eq("+@gpu\n+@batch-2\n")
  end

  it 'leaves an empty allowlist empty' do
    expect(shosts([])).to eq('')
  end

  it 'rejects tags containing additional authorization entries' do
    expect { shosts(["login\n+@other"]) }.to raise_error(/shosts_tags/)
  end
end

RSpec.describe PuppetX::Profile::SshHostCa do
  let(:trusted) { { 'authenticated' => 'remote', 'certname' => 'node1' } }
  let(:instances) { { 'node1' => { 'local_ip' => '192.0.2.1' } } }
  let(:key) { generate('host') }
  let(:ca) { described_class.new(@dir) }
  let(:cache) { File.join(@dir, 'cache') }
  let(:certificate) { File.join(cache, 'node1-cert.pub') }

  def generate(name)
    path = File.join(@dir, name)
    Puppet::Util::Execution.execute(['/usr/bin/ssh-keygen', '-q', '-t', 'ed25519', '-N', '', '-f', path], failonfail: true)
    File.read("#{path}.pub").split[1]
  end

  def issue(public_key = key)
    ca.issue(trusted, public_key, instances, 'int.example.org')
  end

  around do |example|
    Puppet.initialize_settings unless Puppet.settings.global_defaults_initialized?
    Dir.mktmpdir do |dir|
      @dir = dir
      generate('ca')
      example.run
    end
  end

  it 'signs only the authenticated name and inventory aliases' do
    issue
    info = Puppet::Util::Execution.execute(['/usr/bin/ssh-keygen', '-L', '-f', certificate], failonfail: true)
    expect(info).to include('host certificate', 'Key ID: "node1"')
    expect(info.split('Principals:').last.split('Critical Options:').first.split).to eq(%w[node1 node1.int.example.org 192.0.2.1])
  end

  it 'reuses the certificate until the renewal window and then renews once' do
    first = issue
    expect(issue).to eq(first)
    past = Time.now - 24 * 86_400
    File.utime(past, past, certificate)
    renewed = issue
    expect(renewed).not_to eq(first)
    expect(issue).to eq(renewed)
  end

  it 'recreates a disposable cache without changing either CA key' do
    keys = %w[ca ca.pub].map { |file| File.binread(File.join(@dir, file)) }
    first = issue
    expect(Dir.children(cache)).to contain_exactly('node1-cert.pub', 'node1.lock')
    expect(File.stat(cache).mode & 0777).to eq(0700)
    FileUtils.remove_entry(cache)
    second = issue
    expect(second).not_to eq(first)
    expect(issue).to eq(second)
    expect(%w[ca ca.pub].map { |file| File.binread(File.join(@dir, file)) }).to eq(keys)
  end

  it 'moves a legacy certificate without triggering renewal or resetting its age' do
    first = issue
    legacy = File.join(@dir, 'node1-cert.pub')
    File.rename(certificate, legacy)
    FileUtils.remove_entry(cache)
    past = Time.at(Time.now.to_i - 12 * 86_400)
    File.utime(past, past, legacy)
    expect(issue).to eq(first)
    expect(File.mtime(certificate)).to eq(past)
    expect(File.exist?(legacy)).to be(false)
  end

  it 'reissues immediately after a rebuild, address change or CA rotation' do
    first = issue
    new_key = generate('replacement')
    second = issue(new_key)
    instances['node1']['local_ip'] = ''
    third = issue(new_key)
    generate('next')
    File.rename("#{@dir}/next", "#{@dir}/ca")
    File.rename("#{@dir}/next.pub", "#{@dir}/ca.pub")
    expect([first, second, third, issue(new_key)].uniq.length).to eq(4)
  end

  it 'rejects local, unknown and unsafe identities' do
    trusted['authenticated'] = 'local'
    expect { issue }.to raise_error(Puppet::Error, /authenticated/)
    trusted['authenticated'] = 'remote'
    trusted['certname'] = 'other'
    expect { issue }.to raise_error(Puppet::Error, /authenticated/)
    trusted['certname'] = '../node1'
    instances['../node1'] = {}
    expect { issue }.to raise_error(Puppet::Error, /authenticated/)
  end

  it 'rejects extra keys and invalid wire formats' do
    ["#{key}\n#{key}", 'A' * 68, key[0...-1], "#{key} comment"].each do |bad|
      expect { issue(bad) }.to raise_error(Puppet::Error, /Ed25519/)
    end
  end

  it 'compiles the signer and trusts the cluster CA with a single wildcard entry' do
    instances['login1'] = { 'local_ip' => '' }
    File.write("#{@dir}/common.yaml", {
      'terraform' => { 'instances' => instances, 'self' => { 'tags' => ['node'] } },
      'profile::freeipa::base::ipa_domain' => 'int.example.org',
    }.to_yaml)
    Puppet[:hiera_config] = "#{@dir}/hiera.yaml"
    File.write(Puppet[:hiera_config], {
      'version' => 5, 'defaults' => { 'datadir' => @dir, 'data_hash' => 'yaml_data' },
      'hierarchy' => [{ 'name' => 'test', 'path' => 'common.yaml' }],
    }.to_yaml)
    allow_any_instance_of(Puppet::Node).to receive(:trusted_data).and_return(trusted)
    allow(described_class).to receive(:new).with(no_args).and_return(ca)
    path = '/etc/puppetlabs/puppet/ssh-ca/ca.pub'
    public_key = File.read("#{@dir}/ca.pub")
    allow(Puppet::FileSystem).to receive(:exist?).and_call_original
    allow(Puppet::FileSystem).to receive(:exist?).with(path).and_return(true)
    allow(Puppet::FileSystem).to receive(:read_preserve_line_endings).and_call_original
    allow(Puppet::FileSystem).to receive(:read_preserve_line_endings).with(path).and_return(public_key)
    facts = { 'ipa' => { 'installed' => true } }
    Puppet::Pal.in_tmp_environment('ssh_test', modulepath: [File.expand_path('../site', __dir__)], facts: facts) do |pal|
      pal.with_catalog_compiler do |compiler|
        expect(compiler.call_function('profile::ssh_host_certificate', key)).to eq(issue)
        compiler.evaluate_string('include profile::ssh::known_hosts')
        compiler.compile_additions
        resources = compiler.catalog_data_hash['resources']
        file = resources.find { |r| r['title'] == '/etc/ssh/ssh_known_hosts' }
        expect(file['parameters']['content']).to eq("@cert-authority * #{public_key}")
        legacy = resources.find { |r| r['title'] == '/etc/ssh/ssh_config.d/04-ipa.conf' }
        expect(legacy['parameters']['ensure']).to eq('absent')
      end
    end
  end
end
