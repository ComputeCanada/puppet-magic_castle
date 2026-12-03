require 'puppet_pal'
require 'fileutils'
require 'tmpdir'
require 'yaml'

RSpec.describe 'Site class selection' do
  ROOT = File.expand_path('..', __dir__)

  around do |example|
    Dir.mktmpdir('class-selection') do |dir|
      @dir = dir
      @high = {}
      @low = {}
      @defaults = YAML.load_file(File.join(ROOT, 'data/site.yaml'))
      Puppet.initialize_settings unless Puppet.settings.global_defaults_initialized?
      Puppet[:hiera_config] = File.join(dir, 'hiera.yaml')
      Puppet[:vardir] = dir
      Puppet[:strict] = 'warning'
      File.write(Puppet[:hiera_config], {
        'version' => 5,
        'defaults' => { 'datadir' => dir, 'data_hash' => 'yaml_data' },
        'hierarchy' => %w[high low defaults].map { |level| { 'name' => level, 'path' => "#{level}.yaml" } },
      }.to_yaml)
      example.run
    end
  end

  def with_compiler(catalog: false)
    { 'high' => @high, 'low' => @low, 'defaults' => @defaults }.each do |level, data|
      File.write(File.join(@dir, "#{level}.yaml"), data.to_yaml)
    end
    Puppet::Pal.in_tmp_environment('selection_test', modulepath: [File.join(ROOT, 'site'), @dir], facts: {}) do |pal|
      if catalog
        pal.with_catalog_compiler { |compiler| yield compiler }
      else
        pal.with_script_compiler { |compiler| yield compiler }
      end
    end
  end

  def selected(tags = [])
    with_compiler { |compiler| compiler.call_function('profile::site_classes', tags) }
  end

  it 'preserves the complete upstream class lists by default' do
    expect(Puppet).not_to receive(:warn_once)
    defaults = @defaults['magic_castle::site::include']
    mapping = @defaults['magic_castle::site::tags::include']
    mapping.each do |tag, classes|
      expect(selected([tag])).to eq((defaults + classes).uniq)
    end
  end

  it 'allows a global inclusion list to replace defaults, including with an empty list' do
    @high['magic_castle::site::include'] = ['custom::global']
    @low['magic_castle::site::include'] = ['custom::lower']
    expect(selected).to eq(['custom::global'])
    @high['magic_castle::site::include'] = []
    expect(selected).to eq([])
  end

  it 'replaces individual tag lists while retaining other default tags' do
    @high['magic_castle::site::include'] = []
    @high['magic_castle::site::tags::include'] = { 'node' => [] }
    @low['magic_castle::site::tags::include'] = { 'node' => ['custom::lower'], 'custom' => ['custom::extra'] }
    expect(selected(['node'])).to eq([])
    expect(selected(['custom'])).to eq(['custom::extra'])
    expect(selected(['proxy'])).to eq(@defaults['magic_castle::site::tags::include']['proxy'])
    expect(selected(['unknown'])).to eq([])
  end

  it 'retains legacy global overrides without masking them with defaults' do
    @high['magic_castle::site::all'] = ['custom::legacy']
    expect(Puppet).to receive(:warn_once).with(:deprecation, 'magic_castle::site::all', /deprecated/)
    expect(selected).to eq(['custom::legacy'])
  end

  it 'retains legacy tag overrides and hash merging' do
    @high['magic_castle::site::tags'] = { 'node' => ['custom::node'] }
    @low['magic_castle::site::tags'] = { 'node' => ['custom::lower'], 'custom' => ['custom::extra'] }
    expect(Puppet).to receive(:warn_once).with(:deprecation, 'magic_castle::site::tags', /deprecated/)
    result = selected(['node', 'custom', 'proxy'])
    expect(result).to include('custom::node', 'custom::extra', 'profile::jupyterhub::hub')
    expect(result).not_to include('custom::lower', 'profile::jupyterhub::node')
  end

  it 'prefers legacy settings even if replacements are at a higher Hiera level' do
    @low['magic_castle::site::all'] = ['custom::legacy']
    @low['magic_castle::site::tags'] = { 'custom' => ['custom::legacy_tag'] }
    @high['magic_castle::site::include'] = ['custom::new']
    @high['magic_castle::site::tags::include'] = {
      'custom' => ['custom::new_tag'], 'extra' => ['custom::extra'],
    }
    expect(Puppet).to receive(:warn_once).with(:deprecation, 'magic_castle::site::all', /takes precedence/)
    expect(Puppet).to receive(:warn_once).with(:deprecation, 'magic_castle::site::tags', /takes precedence/)
    expect(selected(['custom', 'extra'])).to eq(%w[custom::legacy custom::legacy_tag custom::extra])
  end

  it 'honors empty legacy lists rather than falling back to the new defaults' do
    @high['magic_castle::site::all'] = []
    @high['magic_castle::site::tags'] = { 'node' => [] }
    allow(Puppet).to receive(:warn_once)
    expect(selected(['node'])).to eq([])
  end

  it 'deduplicates global and tag inclusions and makes exclusions win across tags' do
    @high.merge!(
      'magic_castle::site::include' => ['custom::shared', 'custom::global'],
      'magic_castle::site::tags::include' => {
        'one' => ['custom::shared', 'custom::keep'],
        'two' => ['custom::shared', 'custom::keep'],
      },
      'magic_castle::site::exclude' => ['custom::global'],
      'magic_castle::site::tags::exclude' => { 'one' => ['custom::shared'] },
    )
    expect(selected(['one', 'two'])).to eq(['custom::keep'])
    expect(selected(['two'])).to eq(['custom::shared', 'custom::keep'])
  end

  it 'replaces global exclusions at the highest Hiera level and allows clearing them' do
    @high.merge!(
      'magic_castle::site::include' => %w[custom::a custom::b custom::keep],
      'magic_castle::site::exclude' => ['custom::a'],
    )
    @low['magic_castle::site::exclude'] = ['custom::b']
    expect(selected).to eq(%w[custom::b custom::keep])

    @high['magic_castle::site::exclude'] = []
    expect(selected).to eq(%w[custom::a custom::b custom::keep])

    @high.delete('magic_castle::site::exclude')
    expect(selected).to eq(%w[custom::a custom::keep])
  end

  it 'replaces exclusions for the same tag, inherits unrelated tags, and allows clearing a tag' do
    @high.merge!(
      'magic_castle::site::include' => %w[custom::a custom::b custom::c custom::keep],
      'magic_castle::site::tags::exclude' => { 'custom' => ['custom::a'] },
    )
    @low.merge!(
      'magic_castle::site::tags::exclude' => {
        'custom' => ['custom::b'], 'other' => ['custom::c'],
      },
    )
    expect(selected(['custom', 'other'])).to eq(%w[custom::b custom::keep])

    @high['magic_castle::site::tags::exclude']['custom'] = []
    expect(selected(['custom', 'other'])).to eq(%w[custom::a custom::b custom::keep])

    @high['magic_castle::site::tags::exclude'].delete('custom')
    expect(selected(['custom', 'other'])).to eq(%w[custom::a custom::keep])
  end

  it 'matches complete class names with stars spanning namespace boundaries' do
    @high.merge!(
      'magic_castle::site::include' => %w[profile::jupyterhub profile::jupyterhub::node profile::jupyterhub::hub::keytab custom::prefix profile::jupyterhub::],
      'magic_castle::site::exclude' => ['profile::jupyterhub::*'],
    )
    expect(selected).to eq(%w[profile::jupyterhub custom::prefix])
    @high['magic_castle::site::exclude'] = ['*']
    expect(selected).to eq([])
  end

  it 'matches exact exclusions against the whole name and treats regex characters literally' do
    @high.merge!(
      'magic_castle::site::include' => %w[custom::a custom::ab custom::a.b custom::axb],
      'magic_castle::site::exclude' => ['custom::a', 'custom::a.b'],
    )
    expect(selected).to eq(%w[custom::ab custom::axb])
  end

  it 'supports question marks, character ranges, and negated character sets' do
    @high.merge!(
      'magic_castle::site::include' => %w[custom::node1 custom::node12 custom::gpu1 custom::gpu2 custom::gpu3 custom::disk_a custom::disk_b custom::disk_c],
      'magic_castle::site::exclude' => ['custom::node?', 'custom::gpu[1-2]', 'custom::disk_[!ab]'],
    )
    expect(selected).to eq(%w[custom::node12 custom::gpu3 custom::disk_a custom::disk_b])
  end

  it 'supports backslash escapes for literal glob characters' do
    @high.merge!(
      'magic_castle::site::include' => ['custom::*', 'custom::?', 'custom::[ab]', 'custom::a'],
      'magic_castle::site::exclude' => ['custom::\\*', 'custom::\\?', 'custom::\\[ab\\]'],
    )
    expect(selected).to eq(['custom::a'])
  end

  it 'supports globs in tag exclusions without applying them to other instances' do
    @high['magic_castle::site::tags::exclude'] = { 'node' => ['profile::jupyterhu[b]::*'] }
    expect(selected(['node', 'proxy'])).not_to include('profile::jupyterhub::node', 'profile::jupyterhub::hub')
    expect(selected(['proxy'])).to include('profile::jupyterhub::hub')
  end

  it 'uses effective selections for host discovery, including globally included classes' do
    @high.merge!(
      'magic_castle::site::include' => ['custom::global'],
      'magic_castle::site::tags::include' => { 'one' => ['custom::service'], 'two' => ['custom::service'] },
      'magic_castle::site::tags::exclude' => { 'one' => ['custom::*'] },
      'terraform' => { 'instances' => {
        'first' => { 'tags' => ['one', 'two'] },
        'second' => { 'tags' => ['two'] },
        'third' => { 'tags' => [] },
      } },
    )
    with_compiler do |compiler|
      expect(compiler.call_function('profile::gethostnames_with_class', 'custom::service')).to eq(['second'])
      expect(compiler.call_function('profile::gethostnames_with_class', 'custom::global')).to eq(%w[second third])
      expect(compiler.call_function('profile::gethostnames_with_class', 'custom::missing')).to eq([])
    end
    @high['magic_castle::site::exclude'] = ['custom::global']
    with_compiler do |compiler|
      expect(compiler.call_function('profile::gethostnames_with_class', 'custom::global')).to eq([])
    end
  end

  it 'rejects malformed inclusion and exclusion settings' do
    %w[include exclude tags::include tags::exclude].each do |setting|
      @high = { "magic_castle::site::#{setting}" => 42 }
      expect { selected }.to raise_error(Puppet::Error, /type|expects/i)
    end
  end

  [false, true].each do |chaos|
    it "compiles the classifier with exclusions applied before chaos=#{chaos}" do
      @high.merge!(
        'magic_castle::site::include' => %w[selection_test::a selection_test::excluded selection_test::b selection_test::a],
        'magic_castle::site::exclude' => ['selection_test::excluded'],
        'magic_castle::site::enable_chaos' => chaos,
        'terraform' => { 'self' => { 'tags' => [] } },
      )
      # A deterministic stand-in for stdlib's shuffle verifies what is passed to it.
      function_dir = File.join(@dir, 'selection_test/lib/puppet/functions')
      FileUtils.mkdir_p(function_dir)
      File.write(File.join(function_dir, 'shuffle.rb'), <<~CODE)
        Puppet::Functions.create_function(:shuffle) do
          dispatch(:shuffle) { param 'Array[String]', :classes }
          def shuffle(classes)
            raise 'Excluded classes reached shuffle' if classes.include?('selection_test::excluded')
            classes.reverse
          end
        end
      CODE
      with_compiler(catalog: true) do |compiler|
        compiler.evaluate_string("class selection_test::a {}\nclass selection_test::b {}")
        compiler.evaluate_file(File.join(ROOT, 'manifests/site.pp'))
        compiler.evaluate_ast_node
        compiler.compile_additions
        catalog = compiler.catalog_data_hash
        classes = catalog['resources'].select { |resource| resource['type'] == 'Class' }.map { |resource| resource['title'] }
        expect(classes).to include('Selection_test::A', 'Selection_test::B')
        expect(classes).not_to include('Selection_test::Excluded')
        if chaos
          notification = catalog['resources'].find { |resource| resource['type'] == 'Notify' && resource['title'] == 'Chaos order' }
          expect(notification['parameters']['message']).to eq("['selection_test::b', 'selection_test::a']")
        end
      end
    end
  end
end
