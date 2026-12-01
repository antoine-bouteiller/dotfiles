#!/usr/bin/env nix
#! nix shell --inputs-from . nixpkgs#nushell -c nu

use ../update-utils.nu [root_dir github_headers]

const cloudflare_repo = "caddy-dns/cloudflare"
const fake_hash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="

def fetch_latest_cloudflare_version []: nothing -> string {
  http get -H (github_headers) $"https://api.github.com/repos/($cloudflare_repo)/tags?per_page=1"
  | get 0.name
}

def set_sources [cloudflare_version: string, plugin_sources_hash: string] {
  let sources_path = root_dir $env.FILE_PWD $env.PWD | path join "sources.json"
  open $sources_path
  | update cloudflarePluginVersion $cloudflare_version
  | update pluginSourcesHash $plugin_sources_hash
  | save --force $sources_path
}

def main [] {
  let sources_path = root_dir $env.FILE_PWD $env.PWD | path join "sources.json"
  let sources = open $sources_path
  let current_version = $sources.cloudflarePluginVersion
  let current_hash = $sources.pluginSourcesHash
  let latest_version = fetch_latest_cloudflare_version

  print $"Current Cloudflare plugin version: ($current_version)"
  print $"Latest Cloudflare plugin version:  ($latest_version)"

  # The plugin sources hash also depends on the nixpkgs Caddy version.
  set_sources $latest_version $fake_hash

  print "Building to compute new hash..."
  let system = (nix eval --raw --impure --expr "builtins.currentSystem" | str trim)
  let build = (do {
    nix build $".#packages.($system).caddy-with-plugins" --no-link --impure
  } | complete)

  print $build.stdout
  print $build.stderr

  let candidates = ($build.stdout + $build.stderr
    | parse --regex '(?<hash>sha256-[A-Za-z0-9+/=]{44})'
    | get hash
    | where $it != $fake_hash)

  if ($candidates | is-empty) {
    print -e "ERROR: Failed to extract new hash"
    # Restore previous sources.json so a failed run doesn't leave fake_hash committed.
    set_sources $current_version $current_hash
    exit 1
  }
  let new_hash = ($candidates | last)

  set_sources $latest_version $new_hash

  if $current_version == $latest_version and $current_hash == $new_hash {
    print $"caddy-with-plugins is up to date \(Cloudflare ($latest_version), hash unchanged\)"
  } else {
    print $"Updated caddy-with-plugins \(Cloudflare ($latest_version), hash: ($new_hash)\)"
  }
}
