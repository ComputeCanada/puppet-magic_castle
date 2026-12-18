# frozen_string_literal: true

require 'puppet'
require_relative '../site/profile/lib/puppet/type/yield_once'

RSpec.describe Puppet::Type.type(:yield_once) do
  let(:catalog) do
    Puppet.initialize_settings unless Puppet.settings.global_defaults_initialized?
    Puppet::Resource::Catalog.new('yield-test').tap { |c| c.host_config = false }
  end

  def add(type, name, **params)
    resource = Puppet::Type.type(type).new({ title: name, catalog: catalog }.merge(params))
    catalog.add_resource(resource)
    resource
  end

  # Exercise the actual scheduler. A change to how Puppet treats unsuitable
  # resources could otherwise silently break the ordering guarantee.
  def apply_catalog(command)
    add(:notify, 'prerequisite')
    add(:yield_once, 'enrollment', require: 'Notify[prerequisite]', before: 'Exec[prepare]')
    add(:exec, 'prepare', command: command)
    add(:notify, 'install', require: 'Exec[prepare]')
    add(:notify, 'independent')
    add(:notify, 'more work', require: 'Notify[independent]')
    catalog.apply.report.resource_statuses
  end

  it 'drains independent work and resumes dependent resources in the same run' do
    statuses = apply_catalog('/bin/sh -c "exit 0"')
    expect(statuses.keys).to eq([
      'Notify[prerequisite]', 'Notify[independent]', 'Notify[more work]',
      'Yield_once[enrollment]', 'Exec[prepare]', 'Notify[install]',
    ])
    expect(statuses.values.none? { |status| status.failed || status.skipped }).to be(true)
  end

  it 'propagates a preparation failure to enrollment only' do
    statuses = apply_catalog('/bin/sh -c "exit 1"')
    expect(statuses.fetch('Exec[prepare]').failed).to be(true)
    expect(statuses.fetch('Notify[install]').skipped).to be(true)
    expect(statuses.fetch('Notify[more work]').changed).to be(true)
  end
end
