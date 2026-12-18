# frozen_string_literal: true

require 'base64'
require 'digest'
require 'ipaddr'
require 'tmpdir'

module PuppetX
  module Profile
    class SshHostCa
      def initialize(directory = '/etc/puppetlabs/puppet/ssh-ca')
        @directory = directory
        @ca = File.join(directory, 'ca')
      end

      def issue(trusted, key, instances, domain)
        name = trusted['certname']
        unless trusted['authenticated'] == 'remote' && name.is_a?(String) &&
               name.match?(/\A[a-zA-Z0-9_-]+\z/) && instances.key?(name)
          raise Puppet::Error, 'SSH host signing requires an authenticated inventory member'
        end

        # A single Ed25519 wire-format key, with no options, comment or extra lines.
        unless key.match?(%r{\A[A-Za-z0-9+/]{68}\z}) &&
               Base64.strict_decode64(key).start_with?([11].pack('N') + 'ssh-ed25519' + [32].pack('N'))
          raise Puppet::Error, "Invalid SSH Ed25519 host key for #{name}"
        end

        raise Puppet::Error, 'Invalid SSH host domain' unless domain.match?(/\A[a-zA-Z0-9.-]+\z/)

        principals = [name, "#{name}.#{domain}"]
        ip = instances.fetch(name)['local_ip']
        principals << IPAddr.new(ip).to_s unless ip.to_s.empty?
        certificate(name, key, principals.join(','))
      end

      private

      # ssh-keygen preserves the input comment. Use it as a cache key so a
      # rebuild, address change or CA rotation replaces the certificate at once.
      def certificate(name, key, principals)
        fingerprint = Digest::SHA256.hexdigest([File.read("#{@ca}.pub"), principals, key].join("\n"))
        path = File.join(@directory, "#{name}-cert.pub")
        File.open("#{path}.lock", 'w', 0600) do |lock|
          lock.flock(File::LOCK_EX)
          if File.file?(path) && File.mtime(path) > Time.now - 23 * 86_400
            cached = File.read(path)
            return cached if cached.end_with?(" #{fingerprint}\n")
          end

          Dir.mktmpdir('issue-', @directory) do |tmp|
            File.write("#{tmp}/host.pub", "ssh-ed25519 #{key} #{fingerprint}\n")
            Puppet::Util::Execution.execute(
              ['/usr/bin/ssh-keygen', '-q', '-s', @ca, '-h', '-I', name,
               '-n', principals, '-V', '-5m:+30d', "#{tmp}/host.pub"],
              failonfail: true
            )
            File.rename("#{tmp}/host-cert.pub", path)
          end
          File.read(path)
        end
      end
    end
  end
end
