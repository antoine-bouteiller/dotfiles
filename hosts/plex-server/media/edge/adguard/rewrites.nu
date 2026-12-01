def write-atomic [path: string, content: string, mode: string] {
  let tmp = (^mktemp $"($path).XXXXXX" | str trim)
  $content | save --raw --force $tmp
  ^chmod $mode $tmp
  mv --force $tmp $path
}

def main [address_dir: string, yaml: string, ...domains: string, --restart-if-changed] {
  let markers = (glob --no-dir --no-symlink $"($address_dir)/*")
  if ($markers | length) != 1 { return }

  let ip = ($markers | first | path basename)
  let rewrites = ($domains | each {|domain| {domain: $domain, answer: $ip, enabled: true}})
  let config = (open $yaml | default {})
  if $config.filtering?.rewrites? == $rewrites and ($config.filtering?.rewrites_enabled? | default true) {
    return
  }
  if $restart_if_changed {
    ^systemctl --no-block try-restart adguardhome.service
    return
  }

  let filtering = (($config.filtering? | default {}) | merge {
    rewrites_enabled: true
    rewrites: $rewrites
  })
  write-atomic $yaml ($config | upsert filtering $filtering | to yaml) '600'
}
