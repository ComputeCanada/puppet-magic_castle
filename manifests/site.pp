node default {
  $instance_tags = lookup('terraform.self.tags')

  $effective_classes = profile::site_classes($instance_tags)

  if lookup('magic_castle::site::enable_chaos', undef, undef, false) {
    $classes = shuffle($effective_classes)
    notify { 'Chaos order':
      message => String($classes),
    }
  } else {
    $classes = $effective_classes
  }
  include($classes)
}
