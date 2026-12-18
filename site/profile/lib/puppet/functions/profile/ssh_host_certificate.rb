# frozen_string_literal: true

require_relative '../../../puppet_x/profile/ssh_host_ca'

# Only the key is supplied by the agent. Never accept a requested principal,
# hostname or signing key path from a fact.
Puppet::Functions.create_function(:'profile::ssh_host_certificate') do
  dispatch :ssh_host_certificate do
    param 'String', :key
    return_type 'String'
  end

  def ssh_host_certificate(key)
    instances = call_function('lookup', 'terraform.instances')
    domain = call_function('lookup', 'profile::freeipa::base::ipa_domain')
    PuppetX::Profile::SshHostCa.new.issue(closure_scope['trusted'], key, instances, domain)
  end
end
