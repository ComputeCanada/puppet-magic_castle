# Trust Puppet client identities only in the KDC. Publish the IPA CA last.
class profile::freeipa::server::pkinit {
  $ssl = '/etc/puppetlabs/puppet/ssl'
  $kdc = '/var/kerberos/krb5kdc'
  $hosts = profile::gethostnames_with_class('profile::freeipa') - [$trusted['certname']]

  # Existing servers may have been installed with --no-pkinit.
  exec { 'enable IPA PKINIT':
    command => '/sbin/ipa-pkinit-manage enable',
    unless  => '/sbin/ipa-pkinit-manage status | /usr/bin/grep -Fxq "PKINIT is enabled"',
    require => Service['ipa'],
    timeout => 600,
  }

  $trust = {
    'puppet-ca.pem'  => ['pkinit_anchors', 'certs/ca.pem'],
    'puppet-crl.pem' => ['pkinit_revoke', 'crl.pem'],
  }
  $trust.each |$name, $settings| {
    file { "${kdc}/${name}":
      source  => "file://${ssl}/${settings[1]}",
      mode    => '0644',
      require => Exec['enable IPA PKINIT'],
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
      'server' => $trusted['certname'],
      'domain' => lookup('profile::freeipa::base::ipa_domain'),
      'hosts'  => $hosts,
    }),
    mode    => '0600',
    require => Exec['ipa-install'],
  }

  exec { 'configure IPA host enrollment':
    command => $script,
    unless  => "${script} --check",
    timeout => 1200,
    require => [
      File[$script],
      File[$config],
      Exec['ipa_regen_cert'],
      Profile::Freeipa::Admin_exec['hbac_rules'],
      Service['krb5kdc'],
    ],
  }
}
