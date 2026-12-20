require 'bundler/setup'
require 'puppetlabs_spec_helper/rake_tasks'
require 'puppet-lint/tasks/puppet-lint'
require 'puppet-lint-param-docs/tasks'
require 'puppet-syntax/tasks/puppet-syntax'
require 'rspec/core/rake_task'

RSpec::Core::RakeTask.new('spec:class_selection') do |task|
  task.pattern = 'spec/class_selection_spec.rb'
end

RSpec::Core::RakeTask.new('spec:ipa_signing_key') do |task|
  task.pattern = 'spec/ipa_signing_key_spec.rb'
end

task 'spec:ipa_host_groups' do
  sh 'python3', '-B', 'spec/test_ipa_host_groups.py'
end

RSpec::Core::RakeTask.new('spec:ssh_host_ca') do |task|
  task.pattern = 'spec/ssh_host_ca_spec.rb'
end

RSpec::Core::RakeTask.new('spec:jws_signed_file') do |task|
  task.pattern = 'spec/jws_signed_file_spec.rb'
end

RSpec::Core::RakeTask.new('spec:jws_verified_file') do |task|
  task.pattern = 'spec/jws_verified_file_spec.rb'
end

PuppetLint.configuration.send("disable_140chars")
PuppetLint.configuration.log_format = "::%{kind} file=%{path},line=%{line},col=%{column},title=%{check}::%{message}"
PuppetLint.configuration.fail_on_warnings = true
PuppetLint.configuration.send('disable_autoloader_layout')

exclude_paths = [
  "pkg/**/*",
  "vendor/**/*",
  "spec/**/*",
  "site/profile/files/**/*"
]
PuppetLint.configuration.ignore_paths = exclude_paths
PuppetSyntax.exclude_paths = exclude_paths

desc "Run syntax, lint, and spec tests."
task :test => [
  :syntax,
  :lint,
  'spec:class_selection',
  'spec:ipa_signing_key',
  'spec:ipa_host_groups',
  'spec:ssh_host_ca',
  'spec:jws_signed_file',
  'spec:jws_verified_file',
]
