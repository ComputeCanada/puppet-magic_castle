# Trust Puppet client identities only in the KDC. Publish the IPA CA last.
class profile::freeipa::server::pkinit {
  $ssl = '/etc/puppetlabs/puppet/ssl'
  $kdc = '/var/kerberos/krb5kdc'
  $hosts = profile::gethostnames_with_class('profile::freeipa') - [$trusted['certname']]

  $trust = {
    'puppet-ca.pem'  => ['pkinit_anchors', 'certs/ca.pem'],
    'puppet-crl.pem' => ['pkinit_revoke', 'crl.pem'],
  }
  $trust.each |$name, $settings| {
    file { "${kdc}/${name}":
      source  => "file://${ssl}/${settings[1]}",
      mode    => '0644',
      require => Exec['configure IPA host enrollment'],
      notify  => Service['krb5kdc'],
    }
    file_line { "KDC ${name}":
      path    => "${kdc}/kdc.conf",
      line    => "  ${settings[0]} = FILE:${kdc}/${name}",
      after   => '^\s*pkinit_pool\s*=',
      require => File["${kdc}/${name}"],
      notify  => Service['krb5kdc'],
    }
  }

  $script = '/usr/local/sbin/mc-ipa-pkinit'
  $config = '/etc/ipa/mc-pkinit.json'
  file { $script:
    source => 'puppet:///modules/profile/freeipa/mc-ipa-pkinit',
    mode   => '0700',
  }
  file { $config:
    content => stdlib::to_json_pretty({
      'domain' => lookup('profile::freeipa::base::ipa_domain'),
      'hosts'  => $hosts,
    }),
    mode    => '0600',
    require => Exec['ipa-install'],
  }

  # Only changes to the KDC trust files or directives trigger a refresh.
  # Install the mapping first so the initial refresh picks it up.
  exec { 'configure IPA host enrollment':
    command => $script,
    unless  => "${script} --check",
    timeout => 1200,
    require => [
      File[$script],
      File[$config],
      Exec['ipa_server_base_config'],
      Exec['renew IPA service certificates'],
      Exec['hbac_rules'],
      Service['ipa'],
    ],
  }

  cms_signed_file { '/usr/share/ipa/html/mc-ipa-ca.p7m':
    ensure  => present,
    source  => '/etc/ipa/ca.crt',
    cert    => "${ssl}/certs/${trusted['certname']}.pem",
    key     => "${ssl}/private_keys/${trusted['certname']}.pem",
    mode    => '0644',
    require => Service['krb5kdc'],
  }
}
