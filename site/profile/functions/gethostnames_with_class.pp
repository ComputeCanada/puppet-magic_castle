function profile::gethostnames_with_class($class_name) >> Array[String] {
  $instances = lookup('terraform.instances')
  return keys($instances).filter |$hostname| {
    $class_name in profile::site_classes($instances[$hostname]['tags'])
  }
}
