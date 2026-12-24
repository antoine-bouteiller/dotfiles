#!/usr/bin/env nix
#! nix shell --inputs-from . nixpkgs#nushell -c nu

use ../update-utils.nu root_dir

const npm_registry = "https://registry.npmjs.org"

def fetch_package [name: string, version: string]: nothing -> record {
  http get $"($npm_registry)/($name)/($version)"
}

def main [] {
  let sources_path = root_dir $env.FILE_PWD $env.PWD | path join "sources.json"
  let current_version = if ($sources_path | path exists) { open $sources_path | get version } else { "none" }
  let cli = fetch_package "@playwright/cli" "latest"

  print $"Current version: ($current_version)"
  print $"Latest version:  ($cli.version)"

  if $current_version == $cli.version {
    print "Already up to date."
    return
  }

  # The CLI pins exact versions of its only dependencies.
  let dependencies = $cli.dependencies | transpose name version | each {|it| fetch_package $it.name $it.version }
  let packages = [$cli ...$dependencies] | reduce --fold {} {|it, acc|
    $acc | insert $it.name { url: $it.dist.tarball, hash: $it.dist.integrity }
  }

  { version: $cli.version, packages: $packages }
  | to json --indent 2
  | $"($in)\n"
  | save --force $sources_path

  print $"Updated playwright-cli to version ($cli.version)"
}
