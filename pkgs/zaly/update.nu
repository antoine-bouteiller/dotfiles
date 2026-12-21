#!/usr/bin/env nix
#! nix shell --inputs-from . nixpkgs#nushell nixpkgs#nodejs_24 -c nu

use ../update-utils.nu root_dir

def main [] {
  let npm_dir = root_dir $env.FILE_PWD $env.PWD | path join "npm"
  let package_json_path = $npm_dir | path join "package.json"
  let current_version = open $package_json_path | get version
  let latest_version = http get "https://registry.npmjs.org/@zaly/cli/latest" | get version

  print $"Current version: ($current_version)"
  print $"Latest version:  ($latest_version)"

  if $current_version == $latest_version {
    print "Already up to date."
    return
  }

  {
    name: "zaly-wrapper"
    version: $latest_version
    private: true
    dependencies: {"@zaly/cli": $latest_version}
  }
  | to json --indent 2
  | $"($in)\n"
  | save --force $package_json_path

  ^npm install --package-lock-only --ignore-scripts --prefix $npm_dir
  print $"Updated zaly to version ($latest_version)"
}
