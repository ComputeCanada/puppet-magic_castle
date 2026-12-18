# frozen_string_literal: true

require_relative '../../../puppet_x/profile/ipa_ca_jws'
require 'tempfile'

Puppet::Type.type(:jws_signed_file).provide(:openssl) do
  include PuppetX::Profile::IpaCaJws

  desc 'Process compact RS256 signatures for the FreeIPA CA.'

  def exists?
    File.exist?(resource[:path]) || File.symlink?(resource[:path])
  end

  def current?
    path = resource[:path]
    stat = File.lstat(path)
    return false unless stat.file? && (stat.mode & 0o7777) == resource[:mode].oct

    File.binread(path) == signed_content
  end

  # RS256 is deterministic, so comparing the complete signed file detects
  # changes to either the source or the key without a second parsing path.
  def signed_content
    sign(File.binread(resource[:source]), File.binread(resource[:key]))
  end

  def create
    path = resource[:path]
    bundle = signed_content
    Tempfile.create('.jws-', File.dirname(path)) do |tmp|
      tmp.binmode
      tmp.write(bundle)
      tmp.flush
      tmp.chmod(resource[:mode].oct)
      File.rename(tmp.path, path)
    end
  end

  def destroy
    File.unlink(resource[:path])
  end
end
