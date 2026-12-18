# Terraform creates a key for every host except the first Puppet server
# in lexical order. That server creates its key before compiling catalogs.
function profile::ipa_signing_key(
  Pattern[/\A[a-zA-Z0-9_-]+\z/] $server,
  Hash $instances,
) >> String[1] {
  $primary = $instances.filter |$name, $host| { 'puppet' in $host['tags'] }.keys.sort[0]
  if $server == $primary {
    return file("/etc/puppetlabs/puppet/ssl/public_keys/${server}.pem")
  }

  $key = $instances[$server]['puppet_public_key']
  if !$key {
    fail("Missing Terraform Puppet public key for FreeIPA server ${server}")
  }
  return $key
}
