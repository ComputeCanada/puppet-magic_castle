# Changelog
All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/).

## [Unreleased]

### Added

- Added global and tag-based class exclusions with standard glob patterns, sharing class selection between classification and host discovery.

### Changed

- Dropped support for AlmaLinux and Rocky Linux releases before 9.8. Upgrade OpenSSH Server to 9.9 or later before applying the SSH profile. It now enables hybrid post-quantum key exchange and requires RSA keys of at least 3072 bits without changing the system-wide crypto policy.
- Added `magic_castle::site::include` and `magic_castle::site::tags::include`, retaining `all` and `tags` as deprecated aliases.

## [16.2.0] 2026-11-25

### Added

- Added support for Slurm 26.11 (PR #649)
- Added options to configure the Globus collection default directory and storage gateway path restrictions (PR #639)
- Added support for Globus endpoint subscriptions, high-assurance storage gateways with configurable authentication timeouts, and guest collections (PR #642)
- Added `globus-teardown` to remove a Globus node and endpoint before destroying a cluster and disable the Puppet agent to prevent re-registration (PR #643)
- Added documentation on identity reuse constraints and direct project group membership requirements, and moved configuration examples to `docs/config-examples.md` (PR #640)

### Changed

- Restarted Puppet Server after OpenJDK package updates (PR #638)
- Fixed `mkproject` log replay to resume at the correct start index (PR #636)
- Fixed `mkhome` and `mkproject` log replay timestamp matching and timezone offset handling, and waited for successful LDAP operations before provisioning (PR #640)
- Replaced SSSD lookups with direct LDAP queries for account provisioning and `ipa_create_user` dry-run checks (PR #640)
- Reconciled Slurm project associations against direct LDAP group membership; nested group membership is unsupported (PR #640)
- Serialized project actions, coalesced membership updates, and improved retry, cache, filesystem error, and project deletion handling (PR #640)
- Skipped non-POSIX users and users deleted before home provisioning, preserved skeleton symlinks, and limited home SELinux context restoration to skeleton paths (PR #640)
- Moved `mkhome` and `mkproject` settings into `/etc/mkhome-project.conf` (PR #640)
- Used `jupyterhub_node` from CVMFS, named the default kernel `Python bundle`, and loaded `jupyterlab-apps` by default for the Compute Canada software stack (PR #641)
- Changed the default Globus collection browsing directory from `/home/$USER` to `/~/` and saved gateway and collection state files only after successful setup (PR #639)
- Updated the Arbutus NVIDIA vGPU driver to 580.178.04 (PR #644)
- Fixed NVIDIA vGPU installation ordering, skipped module loading during installation, and disabled DRM installation (PR #645)

## [16.1.2] 2026-11-04

### Changed

- Avoided repeated `pvresize` calls for unchanged cloud volumes by requiring a size difference greater than 512 MiB (PR #632)
- Preserved existing home directory files when copying the FreeIPA skeleton (PR #633)
- Fixed project and membership cache matching to prevent partial matches and serialized `mkproject` cache updates and trimming (PR #635)

## [16.1.1] 2026-10-22

### Added

- Added stopping and disabling dnf-automatic in prepare4image.sh (PR #631)

## [16.1.0] 2026-10-21

### Added

- Added `profile::software_stack::version` to pick the software stack version with one hiera key: `2023` for `computecanada` and `2025.06` for `eessi` (PR #614)
- Added support for CephFS mount options at the client and share levels and custom global and client configuration (PR #615, PR #622)
- Added support for custom Slurm prolog and epilog scripts under `/etc/slurm/prolog.d` and `/etc/slurm/epilog.d` (PR #617)
- Added an option to customize the Squid cache directory path (PR #619)
- Added an option to replace the CVMFS alien cache repository configuration template (PR #620)
- Added `profile::slurm::node::cgroup_params` to customize Slurm cgroup configuration (PR #621)
- Added support for setting an external IdP user identifier when creating LDAP users (PR #625)
- Added optional Globus identity mapping through FreeIPA with a dedicated service keytab and JSON schema validation (PR #626)
- Added parameter to allow enabling CVMFS filebundle prefetching (PR #628)
- Added ability for operator to define ldap users and group id (PR #629)

### Changed

- Bumped the default EESSI software stack version to 2025.06 (PR #614)
- Replaced `profile::ceph::client::install::release` with `version`, accepting a version number or release name (PR #615)
- Moved Ceph monitor configuration to the global section and refreshed CephFS mounts on configuration and keyring changes (PR #615)
- Moved Slurm tmpfs cleanup to `epilog.d` on compute nodes with tmpfs mounts enabled (PR #617)
- Allowed Juno CVMFS servers in the default Squid ACLs (PR #618)
- Limited Slurm cgroup configuration to compute nodes (PR #621)
- Consolidated FreeIPA service registration and keytab generation in `profile::freeipa::service_keytab` (PR #626)
- Replaced FreeIPA administrator commands with `profile::freeipa::admin_exec` and improved Kerberos credential cache cleanup and authentication failure handling (PR #626)
- Fixed an overlap in batch creation of LDAP user (PR #629)

## [16.0.3] 2026-10-09

### Changed

- Disabled archive cleanup for account `skel_archives` (PR #612)
- Fixed Ceph client keyring handling and allowed multiple mounts to use the same Ceph share (PR #607)
- Renamed CephFS `share_name` to `access_to` and deprecated `share_name` (PR #607)
- Ensured CephFS shares are mounted before starting account services (PR #607)
- Fixed `ssh-keysign` permissions to allow reading the host private key on Enterprise Linux 9 (PR #613)

## [16.0.2] 2026-10-02

### Changed

- Improve unless condition for `ipa_regen_cert` (PR #610)

## [16.0.1] 2026-09-29

### Changed

- Define output unit of pvs commands as bytes (PR #608)

## [16.0.0] 2026-09-14

### Added
- Added support for Enterprise Linux 10 (PR #575)
- Added environment-specific hieradata and image-building defaults (PR #517)
- Added options to skip FreeIPA client installation, stop SSSD and Slurm services, and install GPU drivers without loading kernel modules (PR #517)
- Added automatic security update configuration with `yum_cron` (PR #580)
- Added post-quantum SSH key exchange algorithms (PR #575)

### Changed
- Replaced Munge authentication with native Slurm authentication (PR #528, PR #591)
- Hardened fail2ban rules for SSH root and invalid-user attempts (PR #589)
- Fixed NFS automount setup and prevented FreeIPA client installation from triggering mounts during `restorecon` (PR #590)
- Fixed CVMFS mount handling when autofs is disabled (PR #581, PR #582)
- Fixed slurm-job-exporter compatibility with Slurm 26.05 (PR #587)
- Bumped puppet-metrix to v1.3.2 and followed its default metrix version (PR #584, PR #585)
- Set the default Metrix authentication type to LDAP
- Bumped Consul to 1.22.7, Prometheus to 3.14.0, and Alertmanager to 0.31.1 (PR #519)
- Updated Puppet module dependencies for Enterprise Linux 10 compatibility (PR #575)
- Fixed `prepare4image.sh` for Enterprise Linux 10 and postrun execution by waiting for Puppet to finish and cleaning up NetworkManager connections (PR #594)
- Fixed Ceph client release defaults for Enterprise Linux 9 and 10 (PR #598)
- Replaced SELinux login mapping commands with `selinux::login` resources and bumped puppet-selinux to v6.0.0 (PR #599)
- Ensured firewall setup completes before applying firewall rules (PR #600)
- Ensured FreeIPA server configuration completes before updating its certificate (PR #604)
- Bumped puppet-jupyterhub to v7.4.1 (PR #605)

### Removed
- Dropped support for Enterprise Linux 8 (PR #575)

## [15.6.1] 2026-07-08

### Changed
- Fixed unmounting NFS and bind-mounted NFS filesystems in `prepare4image.sh` (PR #577)
- Update version of NVidia drivers (PR #576)

## [15.6.0] 2026-07-08

### Added
- Added support for creating Globus v5 endpoints (PR #570)
- Added an option to enable `PreferPoweredUpNodes` in Slurm (PR #574)
- Added support for Slurm 26.05 (PR #574)

### Changed
- Mounted NFS volumes under `/nfs` before creating bind mounts (PR #570)
- Bumped puppetlabs-firewall to v8 (PR #571)
- Bumped concurrent-ruby from 1.3.6 to 1.3.7 (PR #572)
- Bumped puppet-fail2ban to v7.0.0 (PR #568)
- Bumped treydock-globus to 12.1.0 (PR #570)
- Replaced fail2ban `custom_jails` with managed jail creation (PR #568)
- Configured metrix to connect to the Slurm database with a dedicated user (PR #569)
- Ensured httpd is installed and running for metrix (PR #569)
- Disabled `require_tls` for alertmanager local email (PR #567)

### Removed
- Dropped support for Slurm 24.05, 24.11 (PR #574)

## [15.5.0] 2026-06-08

### Added
- Added a Caddy filter to remove scanner noise (PR #562)
- Added the `mc_bootstrap` tag to the remote host consul-template watch (PR #565)

### Changed
- Bumped Slurm Terraform Cloud autoscaler to 0.10.0 (PR #566)
- Bumped puppet-jupyterhub to 7.4.0 (PR #552)
- Bumped puppet-uv to 0.2.0 (PR #553)
- Bumped puppet-metrix to 0.1.2
- Bumped computecanada-metrix to v1.1.1
- Bumped Puppet modules in Puppetfile, including consul, prometheus, selinux, firewall, logrotate, archive, healthcheck, transition, lvm, concat, limits, rsyslog, mount_core, and consul_template (PR #538)
- Replaced derdanne-nfs with puppet-nfs (PR #538)
- Fixed the JupyterHub desktop URL (PR #551)
- Fixed issue #555 in account home creation and LDAP lookup handling (PR #556, PR #557)
- Added group names to Slurm account errors in `modproject`
- Ensured SSH config files are created before applying Augeas changes (PR #560)
- Fixed issue #559 in Prometheus configuration (PR #561, PR #564)
- Fixed the node-exporter service name (PR #564)
- Replaced pki-tomcat logrotate handling with a cron job so daily rotated debug logs are deleted (PR #563)
- Added missing `stdlib::` prefixes to function calls (PR #538)
- Updated rsyslog remote host consul-template handling (PR #538)

## [15.4.1] 2026-05-01

No changes to Puppet code.

Refer to [magic_castle changelog](https://github.com/ComputeCanada/magic_castle/blob/main/CHANGELOG.md)

## [15.4.0] 2026-04-25

### Added
- Added support for `TFE_PROXY_URL` in Slurm autoscaling secrets (PR #549)
- Added Slurm GRES support for GPU types defined in instance specs (PR #542)
- Added configuration support for NVIDIA vGPU gridd and client token files (PR #540)
- Added GPU installation and configuration documentation (PR #546)
- Added missing documentation for Puppet parameters (PR #547)

### Changed
- Bumped Slurm Terraform Cloud autoscaler to 0.9.0 (PR #548)
- Bumped puppet-jupyterhub to v7.3.0
- Bumped metrix to 1.7.0 (PR #539)
- Bumped slurm-job-exporter to 0.4.12 (PR #545)
- Upgraded puppetlabs-mysql, puppetlabs-stdlib, puppet-squid, and puppet-uv modules (PR #534)
- Installed NVIDIA Data Center GPU Manager for vGPU nodes (PR #545)
- Improved NVIDIA vGPU binary installer handling and library symlink creation (PR #540)
- Refreshed slurm-job-exporter when GPU services restart (PR #543)
- Fixed Slurm GRES warnings and improved `nvidia_gres.sh` type handling (PR #541)
- Fixed CUDA repository URL generation for GPU installation
- Configured Ceph mounts and bind mounts with `_netdev` to avoid systemd cycles (PR #533)
- Allowed metrix login nodes to be selected from configurable login tags (PR #536)
- Fixed MariaDB module enablement for metrix (PR #534)
- Improved missing documentation validation and limited pull request scans to modified Puppet files
- Bumped GitHub Actions dependencies for checkout and Terraform setup

## [15.3.1] 2026-03-24

No changes to Puppet code.

Refer to [magic_castle changelog](https://github.com/ComputeCanada/magic_castle/blob/main/CHANGELOG.md)

## [15.3.0] 2026-03-24

### Added
- Added a logrotate definition for httpd (PR #523)
- Added support for external NFS servers (PR #326)
- Added support for Slurm 25.11 (PR #529)
- Added documentation on CephFS and BindMount types (PR #531)
- Added support to override `mon_host` for each CephFS share and made it optional at the client level (PR #530)
- Added documentation for the CephFS `mon_host` type (PR #530)

### Changed
- Fixed issue #433 (PR #525)
- Fixed the name of the `named` service for RHEL8 (PR #527)
- Ensured `idm:DL1` is enabled before installing ipa rpm (PR #527)
- Ensured `/etc/ssh/sshd_config.d` is created before installing the ipa client (PR #527)
- Bumped the mariadb module version for metrix (PR #527)
- Added missing package `sssd-dbus` to `freeipa::base` (PR #527)

### Removed
- Dropped support for Slurm 23.11 (PR #529)


## [15.2.1] 2026-02-26

### Added
- Added workflow that scans for missing variable in readme (PR #512)
- Added missing variables to readme (PR #512)

### Changed
- Bumped autoscaler version to 0.8.1 (PR #513)
- Configure caddy to fix issue #524 (PR #522)
- Improved incus_report.sh error handling to report failure when puppet report could not be fetched (PR #516)
- Improved incus_report.sh total grep (PR #516)

### Removed
- Removed UsePSS in slurm.conf (PR #514)

## [15.2.0] 2026-02-11

### Added
- Enabled dirsrv access log compression (PR #489)
- Added log rotation log received by rsyslog (PR #489)
- Added log rotation rules (PR #487)
- Added notification to service ip6tables when recreating tmpfiles (PR #494)
- Added a github action to test the PR in a complete MC cluster with incus (PR #475)

### Changed
- Restricted access to dmesg to admin (PR #486)
- Update ruby version and puppet version in GitHub action (PR #490)
- Bump puppetserver allocated ram to 1024Mo (PR #492)
- Improved swap config (PR #485)
- Fixed Mokey email link (PR #491)
- Fixed issue #347 "slurmctld does not start when node count is 0 " (PR #493)
- Increased polling_frequency of wait_for ipa_https (PR #495)
- Pioritized freeipa server installation in puppet by tuning site.yaml (PR #502)
- Fixed issue #498 "New MC deployment crashes if only shared volumes are used" (PR #500)
- Bumped puppet-jupyterhub to v7.2.1 (PR #504)
- Changed cvmfs-repo source and bumped version to 7.2 (PR #505)
- Fixed issue #507 "sysctl: permission denied on key "kernel.dmesg_restrict" when using incus" (PR #508)
- Fixed issue #509 "puppetserver becomes unreachable for a short period during first configuration round" (PR #510)

### Removed
- Removed automatic upgrade of systemd (PR #484)
- Removed swap from compute nodes (PR #485)

## [15.1.0] 2025-11-28

### Added
- Added parameter ldapclient_domain (PR #470)
- Added support for Features in the node list. Comes from the instances list in terraform file (PR #479)
- Added option to configure puppetserver params that have impact on RAM (PR #482)

### Changed

- Made export_paths and share_names *additive* lists instead of replacing resources configured from terraform (PR #478)
- Fixed issue #480 - 389 LDAP service can crash and puppet won't restart it (PR #481)
- Replaced facts['architecture'] by facts['os']['architecture'] (PR #477)

### Removed
- Removed puppet-yum from Puppetfile (PR #483)

## [15.0.1] 2025-11-07

### Changed
- Fixed issue #471 - /etc/mailname was declared twice on relayhost.

## [15.0.0] 2025-10-22

### Added
- Added support for incus provider (PR #446)
- Added a test for the existence of log subfolder before wiping in prepare4image.sh (PR #456)
- Added documentation on setting up duo, cron, sudo, and haproxy (PR #417)
- Added support for specifying bsoft, bhard, isoft, ihard quotas (PR #455)
- Added support for client side quotas (PR #447)
- Added configuration of the cvmfs root directory (PR #465)
- Added service metrix (Trailblazing Turtle) via Puppetfile (PR #349)

### Changed
- Improved error handling in mkhome and mkproject and add chunking of user/group creation. (PR #450)
- Had haveged installed only on Rocky/Alma 8. (PR #445)
- Adapted puppet code to better support unprivileged containers (PR #457)
- Disabled user limit setting when running in containers (PR #459)
- Fixed usernames format when piping in modproject pipe (PR #461)
- Email are now routed through a single relay host (PR #145)
- Bumped cuda drivers to version currently used by the Alliance (PR #462)
- Bumped puppet-jupyterhub to v7.0.1
- Improved logic of daemons creating users, groups and folders (PR #454)

### Removed
- Removed pilot.eessi-hpc.org from cvmfs repository list (PR #458)


## [14.3.0] 2025-05-22

### Added
- Added parameters to define suspend and resume rates in Slurm (PR #421)
- Added dependency on kmod::load for nvidia-mig-parted apply (PR #422)
- Added annotations using `rake test` results (PR #423)
- Added bootstrap tag to profile::vector
- Added an alias for sudoer account to display eyaml bootstrap values (PR #426)
- Added a default robots.txt that disallows indexing of reverse proxy subdomains (PR #427)
- Added puppet metrics to Prometheus using puppet reporter (PR #434)
- Added 25.05 to list of available slurm versions

### Changed
- Declaration of physical_volume is now ignored if device isn't found
- Fixed munge systemd service file (PR #431)
- Bumped puppet-jupyterhub to 6.8.1
- Made prometheus related services virtual puppet resources (PR #432)
- Moved require Tcp_conn_validator['consul'] to profile::consul (PR #435)
- Improved integration Slurm prometheus exporter (PR #436)
- Made sure all services using them are stopped before GPU drivers are unloaded (PR #438)
- Fixed issues that prevents mgmt and nfs tags to be greater than 1 (PR #440)
- Bumped slurm to 24.11 (#419)
- Fixed iptables missing /run/lock/subsys (PR #444)

## [14.2.1] 2025-02-21

### Changed
- Bumped Slurm Terraform Cloud autoscaler to 0.6.1
- Bumped puppet-jupyterhub to 6.8.1

## [14.2.0] 2025-02-20

### Added

- Added a check on hostname length before calling ipa-client-install (PR #403)
- Added an epel dependency on package slurm
- Defined restart for httpd in FreeIPA
- Added include sssd::client in freeipa::server
- Added option to define custom weight for nodes in slurm (PR #410)
- Added option to define mkfs_options for volumes (PR #408)
- Added option to restrict NVIDIA profiling (PR #413)
- Added a parameter to grant groups ssh access to compute nodes (PR #350)
- Add support for NVIDIA Grid VGPU in Azure (PR #411)

### Changed

- Replaced ipa commands by batch python script with ipa console (PR #404)
- Replaced mokey user by mokey service
- Replaced dns records wait_for by just ipa_https
- Configured internal domain as ipa_domain in only in common.yaml
- Replaced consul template for slurm.conf by Puppet function + Terraform data (PR #401)
- Replaced "include consul" by "include profile::consul" in `software_stack`
- Bumped puppet-jupyterhub to 6.8.0
- Refactored volumes definition (PR #412)
- Moved authentication methods to its own sshd config file (PR #416)
- Generalized local_user to make more parameters parametrizable (PR #312)

### Removed

- Removed munge's epel yumrepo requirement (PR #402)
- Droped support for ext3 (PR #412)

## [14.1.3] 2025-01-29

No changes to Puppet code.

Refer to [magic_castle changelog](https://github.com/ComputeCanada/magic_castle/blob/main/CHANGELOG.md)

## [14.1.2] 2024-11-19

No changes to Puppet code.

Refer to [magic_castle changelog](https://github.com/ComputeCanada/magic_castle/blob/main/CHANGELOG.md)

## [14.1.1] 2024-11-19

No changes to Puppet code.

Refer to [magic_castle changelog](https://github.com/ComputeCanada/magic_castle/blob/main/CHANGELOG.md)

## [14.1.0] 2024-11-17

### Added

- Added a dependency to ipa-install-client exec on resources that takes most of the configuration time.
This levels the configuration time of instances resulting in the cluster configuration time corresponds
to the management instance configuration time.

## [14.0.0] 2024-11-12

### Added

- Added ability to define gieradata per instances group (PR #324)
- Added option to disable CVMFS_STRICT_MOUNT (PR #335)
- Added option to install additional OS packages (PR #290)
- Added enable_scrontab to slurm::base (PR #329)
- Added support for vector.dev (PR #356)
- Added user quota support with XFS (PR #308)
- Added puppet-forge's rsyslog (PR #321)
- Added support for Slurm 23.11 (PR #359)
- Added support for Slurm 24.05 (PR #364)
- Added perl-Sys-hostname in base slurm when os major >= 9 (PR #366)
- Added option to disable Slurm's spank plugin to manage tmpfs mounts (PR #337)
- Added authenticationmethods param to local user (PR #340)
- Added option for user to specify CephFS version (PR #380)
- Provided JupyterHub the ability to create users in FreeIPA (PR #397)

### Changed

- Fixed issue #351 - "prepare4image.sh fails to run to completion..." (PR #352)
- Generalized ceph.pp to allow multiple cephfs mounting (PR #313)
- Adjusted user limits on compute node (PR #311)
- Refactored NFS server and client to allow running nfs and mgmt on distinct instances (PR #300)
- Improved prepare4image.sh handling of mounted volumes (#338)
- Added firewall definition to bootstrap
- Made profile::sssd module works on its own with or without profile::freeipa (PR #330)
- Replaced file_line by sshd_config provider for UseDNS and HostbasedAuthentication (PR #367)
- Fixed Arbutus vgpu rpm src (PR #369)
- Changed Nvidia driver source to stream - proprietary version (PR #373)
- Made prepare4image.sh remove only puppet data cache directories
- Replaced nvidia-persistenced user by dynamic systemd user (PR #383)
- Bumped nvidia driver to v550-dkms
- Upgraded default Compute Canada environment to StdEnv/2023 (PR #390)
- Bumped puppet-jupyterhub to 6.3.0

### Removed

- Removed branching related to CentOS 7 (PR #358)
- Pruned slurm versions no longer supported by SchedMD (PR #365)

## [13.5.0] 2024-04-11

### Added

- Support for NVIDIA MIG (PR #276)
- Support for AWS EFA (PR #331)

### Changed

- Bumped Slurm version to 23.02 (PR #276)

### Removed

- Removed support for Slurm 20.11 (PR #276)

## [13.4.0] 2024-04-09

### Added
- Added class `software_stack` (PR #304)
- Enabled Prometheus alertmanager for mgmt (PR #318)
- Added support for ssh authorized keys options (PR #344)

### Changed

- Moved software stack content out of cvmfs class into its own class (PR #304)
- Fixed cvmfs configuration order in Puppet (PR #310)
- Improved error handling in mkhome and mkproject daemon by implementing pipeline with shell fifo (PR #328)
- Improved mkproject daemon handling of error and of group locking (PR #346)

### Removed

- Remove profile::mfa::provider from common.yaml

## [13.3.2] 2024-02-19

### Changed
- Bumped puppet-jupyterhub to 5.0.4

## [13.3.1] 2024-01-17

### Changed
- Moved Default=YES from PartitionName=DEFAULT to PartitionName=cpubase_by_core1 in slurm.conf

## [13.3.0] 2024-01-15

### Changed
- Update EESSI for software.eessi.io (#294)
- Moved default partition parameters to DEFAULT

### Added
- Added a parameter to configure slurm.conf addendum (#257)
- Defined a value for ReturnToService in slurm.conf (#288)
- Defined a value for ResumeFailProgram in slurm.conf (#291)
- Defined PrivateData=cloud in slurm.conf for Slurm < 23.02 (#293)

### Removed

- Removed scontrol_update_state resource from profile::slurm::node

## [13.2.1] 2024-01-12

No changes to Puppet code.

Refer to [magic_castle changelog](https://github.com/ComputeCanada/magic_castle/blob/main/CHANGELOG.md)

## [13.2.0] 2024-01-09

### Added

- Added support for FreeIPA automembership rule (#287)

### Changed

- Bumped Slurm autoscale TFE version to 0.5.1 (#296)
- Changed default MOTD to an empty string
- Moved mkhome and mkproject logic to bash function (#287)

## [13.1.0] 2023-10-27

### Added

- Added ability to define login node MOTD using puppetlabs-motd

### Changed

- Moved mkhome and mkscratch logic in bash functions.
- Removed infinite while loop in mhome (#281)
- File `/etc/hosts` is now generated from a template instead of appending hosts (#282)
- prepare4image.sh now removes cluster specific content from /etc/hosts (#277)

## [13.0.0] 2023-10-13

### Added

- Added selinux module for Caddy read access to somaxconn
- Added resource collectors to define requirements for service `slurmd`. The resource
collector requirements only apply if their corresponding class is included in the site
definition.
- Added `include mysql::server`` in classes that needs a MySQL server.
- Added missing sssd service include to jupyterhub::hub
- Added include epel in fail2ban and ceph
- Added include profile::gpu in profile::slurm::node
- Added include epel to slurm::base
- Added ensurance /etc/ssh/ssh_known_hosts exists
- Added require Class['consul::reload_service'] to wait_for slurmctld host
- Added missing include consul_template in cvmfs.pp
- Added ability to add extra environment variables to CVMFS site.sh
- Added ability for user to shuffle module include in site.yaml (`magic_castle::site::enable_chaos`)
- Added support for Rocky / Alma Linux 9

### Changed

- Refactored `profile::reverse_proxy` to allow arbitrary subdomain and proxy definition
- Replaced `require profile::accounts` by resource collection in `ldap_users`
- Replaced bootstrap.sh puppet command by application of all resources tagged as `mc_bootstrap`
- Replaced require by resource collector in profile::accounts
- Moved `mysql::server` out of `slurm::accounting` and in hieradata
- Redirected output of ipa-client-uninstall_bad-hostname onlyif curl command to /dev/null
- Udpated fail2ban module to 4.2.0
- Moved swap file defintion from profile::base to common.yaml
- Moved xauth from profile::base to profile::slurm::base
- Moved puppet cache mode change from profile::base to profile::consul::puppet_watch
- Moved ssh config and ssh_known_hosts from profile::base to their own classes
- Moved consul_template from profile::base to profile::consul
- Merged profile::consul::server and profile::consul::client classes
- Moved CentOS powertools repo enabling to its own class
- Moved /etc/hosts definition to its own class
- Moved sssd service to its own class
- Replaced site.pp by site.yaml
- Fixed sed_fqdn onlyif
- Replaced sed_host_puppet by sed_host_wo_fqdn
- Fixed key used slurm_compute_weights to retrieve instances' memory ('ram' instead of 'realmemory')
- Bumped slurm-autoscale-tfe version to v0.4.0
- Improved prepare4image.sh script (#256)

### Removed
- Removed service clean-nfs-rbind
- Removed class profile::mfa
- Removed `require profile::base` from profile::nfs::server
- Disabled unused epel repos
- Removed profile::nfs exec `exportfs -ua; cat...; exportfs -a`
- Removed puppet alias from etc/hosts

## [12.6.7] 2023-09-29

### Changed
- Fixed VGPU identification facts when dealing with NVIDIA A100 and more than one gpus. (#268)

## [12.6.6] 2023-09-29

### Changed
- Fixed Compute Canada CVMFS rpm package name and source.

## [12.6.5] 2023-09-22

### Changed
- Fix regression introduced in #263

## [12.6.4] 2023-09-22

### Added
- Added a `fail()` call if `computecanada` is being initialized on an instance with a non `x86-64` CPU.

### Changed
- Moved cvmfs.pp code related to `RSNT_ARCH` under if `computecanada` branch.

## [12.6.3] 2023-09-22

### Changed
- Bumped cmdntrf-consul_template to v2.3.5 to support aarch64
- Fixed issue with CVMFS configuration when there are no `/scratch` NFS export (#262)

## [12.6.2] 2023-09-21

### Changed
- Updated puppetlabs-mysql to 13.3.0 (#261)

## [12.6.1] 2023-09-11

### Changed
- Fix `slurm_compute_weights` sort on ram instead of realmemory

## [12.6.0] 2023-06-29

### Added
- Added GPU monitoring with Prometheus and improve global compute node monitoring configuration (#237)
- Added `2` as a possible return code when creating HBAC rules
- Add definition `seluser` to alien cache folder.

### Changed
- Updated consul to 1.15 (#245)
- Enabled multi-servers consul configuration (#245)
- Moved from puppet facts to Terraform data to identify the ethernet interface connected to the local network. (#247)
- Bumped puppet-jupyterhub to v4.6.4


## [12.5.0] 2025-06-06

### Added
- Added support  Add support for CVMFS alien cache (#204)

### Changed
- Removed hardcoding of python 3.6 for slurm autoscale virtualenv

## [12.4.0] 2023-05-04

### Added
- Added automembership rule for users who self sign-up with Mokey
- Added HBAC rules to allow self signup user to connect

### Changed
- Defined missing variable `$cidr` in `profile::nfs::server::export_volume`.
- Added a before `Package['cvmfs']` clause for `cvmfs` user and `cvmfs-reserved` group.
- Changed the default FreeIPA user shell from `/bin/sh` to `/bin/bash`.
- Bumped puppet-jupyterhub to v4.6.1

## [12.3.0] 2023-02-22

### Changed
- Fixed mkhome daemon to retry initial rsync of a LDAP user's home (#218, #219)
- Fixed LDAP TLS certificate to add ipa subdomain (#215)
- Moved `consul_template::watch` of `slurm-consul.conf` in `slurm::base` (#221, #222)
- Consolidated generation of `/etc/hosts` in a single class `profile::base` (#221, #225)

### Added
- Activated SSH hostbased authentication on compute nodes, from login and compute nodes. (#5, #217)
- Added automatic generation of HBAC rules for LDAP users based on instance tags (#221, #225)
- Added a mount bind of NFS exports on the NFS server if the LDAP users can connect to it (#221, #224)
- Add mising profile:slurm::submitter class to profile::jupyterhub::hub (#227, #230)
- Added creation of Slurm partitions based on the compute node hostname prefixes(#38, #226)

### Removed
- Removed Singularity class. `apptainer` is now provided by CVMFS. (#216)

## [12.2.0] 2023-02-02


### Changed
- Bump puppet-jupyterhub to 4.5.0

## [12.1.0] 2023-01-17

### Added
- Added eyaml lookup in hiera.yaml
- Added generation of ipa admin password to bootstrap.sh
- Added resource allowing reset of ipa admin password
- Added generation of consul token, freeipa admin password, mysql password, munge token to bootstrap script
- Defined a specific password for directory server
- Added a specific password for slurmdbd
- Added management of LDAP user password in Puppet - guest password can now be resetted by changing the hieradata
- Added documentation

### Changed
- Replaced mokey password lookup by class variable

### Removed

## [12.0.0] 2023-01-16

### Added

- [account] Added rsync package installation (package was missing from some base image)
- [account] Added unique filter on username when creating accounts
- [base] Added magic-castle-release file in `/etc` (PR #208)
- [base] Added generation of `/etc/hosts` from `terraform_data.yaml` information for compute nodes (PR #208)
- [base] Added definition of /etc/ssh/ssh_known_hosts for compute node (PR #208)
- [base] Added a script `prepare4image.sh` that prepare an instance to be snapshot. (PR #208)
- [cvmfs] Added cvmfs local user
- [singularity] Added singularity to the list of EPEL exclusion
- [slurm] Added definition of `node.conf` using `terraform_data.yaml` information (PR #208)
- [slurm] Added ResumeProgram and SuspendProgram option allowing Slurm to autoscale with Terraform Cloud (PR #208)
- [slurm] Added virtual environment and installation of Slurm TFE autoscale Python package (PR #208)
- [slurm] Added new file `/etc/slurm/env.secrets` containing environment variable to interact with TFE (PR #208)
- [slurm] Added version to slurm and slurmdbd package name installation


### Changed

- [consul] Added timestamp payload support in `puppet_event_handler` and improved logic
- [cvmfs] Updated source of cvmfs-repo
- [freeipa] Moved `kinit_wrapper` creation to `freeipa::server` (PR #208)
- [gpu] Improved GPU driver symlink creation to avoid creating invalid symlinks on first Puppet run (PR #209)
- [gpu] Fixed nvidia-persistenced /var/run folder
- [nfs] Fixed volume pool to keep only unique volumes
- [puppetfile] Bumped puppet-jupyterhub version to v4.3.6
- [slurm] Moved node weight computation from a consul plugin to a Puppet function (PR #208)
- [slurm] Simplified COPR slurm yumrepo definition (PR #208)
- [slurm] Moved definition of `gres.conf` from node to base (PR #208)
- [slurm] Fixed slurmdbd regex (PR #208)
- [slurm] Fixed source of spank-cc-tmpfs_mount for Slurm 22.05 (PR #208)
- [slurm] Configured default state of compute node to CLOUD

### Removed

- [base] Removed magic castle plugin rpm install
- [base] Removed owner and group definition in `/var/puppet/cache`
- [base] Removed ssh-rsa from HostKeyAlgorithms and PubkeyAcceptedKeyTypes
- [freeipa] Removed PTR record creation from `freeipa::client`
- [gpu] Removed nvidia_driver_version fact (PR #209)
- [slurm] Removed consul-template generation of node.conf (PR #208)
- [slurm] Removed support for Slurm 19.08 (PR #208)
- [slurm] Dropped NVML usage in gres.conf (incompatible with cloud state node) (PR #208)
- [slurm] Removed NVML enabled Slurm yum repo
