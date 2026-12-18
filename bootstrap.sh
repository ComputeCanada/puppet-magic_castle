#!/bin/sh
# Initialize random hieradata values
set -e
PATH=$PATH:/opt/puppetlabs/puppet/bin
# Keep the SSH host CA across environment updates and Puppet TLS renewals.
ssh_ca=/etc/puppetlabs/puppet/ssh-ca
install -d -m 0700 -o puppet -g puppet "$ssh_ca"
if [ ! -f "$ssh_ca/ca" ]; then
    runuser -u puppet -- ssh-keygen -q -t ed25519 -N '' -C mc-host-ca -f "$ssh_ca/ca"
fi

PKCS7_KEY="/etc/puppetlabs/puppet/eyaml/boot_public_key.pkcs7.pem"
ENC_CMD="eyaml encrypt -o block --pkcs7-public-key=${PKCS7_KEY}"
(
    $ENC_CMD -l 'jupyterhub::prometheus_token' -s $(uuidgen)
    $ENC_CMD -l 'profile::consul::acl_api_token' -s $(uuidgen)
    $ENC_CMD -l 'profile::slurm::base::auth_key' -s $(openssl rand 1024 | openssl enc -A -base64)
    $ENC_CMD -l 'profile::slurm::accounting::password' -s $(openssl rand -base64 9)
    $ENC_CMD -l 'profile::freeipa::mokey::password' -s $(openssl rand -base64 9)
    $ENC_CMD -l 'profile::freeipa::server::ds_password' -s $(openssl rand -base64 9)
    $ENC_CMD -l 'profile::freeipa::server::admin_password' -s $(openssl rand -base64 9)
    $ENC_CMD -l 'metrix::password' -s $(openssl rand -base64 9)
    $ENC_CMD -l 'metrix::slurm_password' -s $(openssl rand -base64 9)
    $ENC_CMD -l 'metrix::root_api_token' -s $(openssl rand -hex 20)
) > /etc/puppetlabs/code/environments/production/data/bootstrap.yaml

# Apply bootstrap classes if any
puppet apply /etc/puppetlabs/code/environments/production/manifests/site.pp  --tags mc_bootstrap
