# Resolve direct class selections for both classification and host discovery.
Puppet::Functions.create_function(:'profile::site_classes') do
  dispatch :site_classes do
    param 'Array[String]', :tags
    return_type 'Array[String]'
  end

  def site_classes(tags)
    included = inclusion('include', 'all', 'Array[String]', [])
    tag_classes = inclusion('tags::include', 'tags', 'Hash[String, Array[String]]', {})
    excluded = setting('exclude', 'Array[String]', [])
    tag_exclusions = setting('tags::exclude', 'Hash[String, Array[String]]', {})

    candidates = (included + tags.flat_map { |tag| tag_classes.fetch(tag, []) }).uniq
    patterns = (excluded + tags.flat_map { |tag| tag_exclusions.fetch(tag, []) }).uniq
    # Only '*' is special. Anchor the entire name and treat all other characters literally.
    matchers = patterns.map do |pattern|
      Regexp.new('\\A' + Regexp.escape(pattern).gsub('\\*', '.*') + '\\z')
    end
    candidates.reject { |name| matchers.any? { |matcher| matcher.match?(name) } }
  end

  def setting(suffix, type, default)
    call_function('lookup', {
      'name' => "magic_castle::site::#{suffix}",
      'value_type' => Puppet::Pops::Types::TypeParser.singleton.parse(type),
      'default_value' => default,
    })
  end

  def inclusion(preferred, legacy, type, default)
    previous = setting(legacy, "Optional[#{type}]", nil)
    return setting(preferred, type, default) if previous.nil?

    message = "magic_castle::site::#{legacy} is deprecated; use magic_castle::site::#{preferred}. " \
      'The legacy setting takes precedence while it is configured.'
    Puppet.warn_once(:deprecation, "magic_castle::site::#{legacy}", message)
    # Legacy tag overrides replace individual lists while inheriting other tags.
    return setting(preferred, type, default).merge(previous) if previous.is_a?(Hash)

    previous
  end
end
