#!/usr/bin/env nu
# Run on the VM with Nushell from the archived nixpkgs input.
use config.nu *

def check-user [expected_user: string] {
  if (^id -un | str trim) != $expected_user {
    error make {msg: 'SSH login must match the evaluated VM home username'}
  }
}

def 'main prepare' [expected_user: string, nix: string] {
  check-user $expected_user
  ^sudo mkdir -p /etc/nix /etc/ssh/sshd_config.d

  # Keep profile generations for rollback; the system profile owns Nix and CA roots.
  let profile = '/nix/var/nix/profiles/default'
  if (^readlink -f $profile | str trim) != $nix {
    ^sudo $"($nix)/bin/nix-env" --profile $profile --set $nix
  }

  # Retire Determinate's service, not its store or user profiles. Its generated config
  # is disposable; preserve it for rollback and continue including user overrides.
  if ('/etc/systemd/system/determinate-nixd.socket' | path exists) {
    let backup = '/etc/nix/before-dotfiles'
    ^sudo install -d -m 700 $backup
    for file in [/etc/nix/nix.conf /etc/systemd/system/nix-daemon.service /etc/systemd/system/nix-daemon.socket /etc/systemd/system/determinate-nixd.socket] {
      if (^sudo test -e ($backup | path join ($file | path basename)) | complete).exit_code != 0 {
        ^sudo cp --dereference $file $backup
      }
    }
    ^sudo systemctl disable --now determinate-nixd.socket
    ^sudo systemctl stop nix-daemon.service nix-daemon.socket
    "!include nix.custom.conf\n" | ^sudo tee /etc/nix/nix.conf out> /dev/null
    ^sudo rm /etc/systemd/system/determinate-nixd.socket
  }

  # Unlike hosts/base.nix, drop build inputs: the VM never evaluates, and its disk is small.
  "build-users-group = nixbld\nauto-optimise-store = true\n" + (nix-config) + "\n" | ^sudo tee /etc/nix/dotfiles.conf out> /dev/null
  let config = ^sudo cat /etc/nix/nix.conf | complete
  if 'include dotfiles.conf' not-in ($config.stdout | lines) {
    "\ninclude dotfiles.conf\n" | ^sudo tee -a /etc/nix/nix.conf out> /dev/null
  }
  for unit in [nix-daemon.service nix-daemon.socket] {
    ^sudo ln -sfn $"($profile)/lib/systemd/system/($unit)" $"/etc/systemd/system/($unit)"
  }
  # The installer's root profiles pin its own Nix and a nixpkgs channel; the default profile replaces both.
  let installer_profiles = glob '/nix/var/nix/profiles/per-user/root/{channels,profile}*'
  if ($installer_profiles | is-not-empty) {
    ^sudo rm -f ...$installer_profiles
  }
  ^sudo systemctl daemon-reload
  ^sudo systemctl enable --now nix-daemon.socket
  ^sudo systemctl restart nix-daemon.service
  "AcceptEnv SOPS_AGE_KEY\n" | ^sudo tee /etc/ssh/sshd_config.d/50-sops-age.conf out> /dev/null
  # Rex clients reach the server socket through `ssh -L`; the image's sshd_config disables it.
  "AllowStreamLocalForwarding yes\n" | ^sudo tee /etc/ssh/sshd_config.d/50-rex.conf out> /dev/null
  ^sudo systemctl reload ssh
  # User services, such as the Rex server, would otherwise stop with the last SSH session.
  ^sudo loginctl enable-linger $expected_user
}

def 'main activate' [expected_user: string, activation_drv: string, nh: string, root: string, sops_key_file: string] {
  check-user $expected_user
  if ($env.SOPS_AGE_KEY? | is-empty) {
    error make {msg: 'Activation needs SOPS_AGE_KEY for sops-nix'}
  }
  step 'Building home configuration'
  let result = ^/nix/var/nix/profiles/default/bin/nix build --out-link $root --json $"($activation_drv)^out" | from json
  # sops-nix runs only while this file exists, so the key never outlives activation.
  ^install -D -m 600 /dev/null $sops_key_file
  try {
    $env.SOPS_AGE_KEY | save --force $sops_key_file
    ^$nh home switch ($result | get 0.outputs.out)
  } catch {|err|
    rm --force $sops_key_file
    error make {msg: $err.msg}
  }
  rm --force $sops_key_file
  step 'Cleaning old generations'
  # Interrupted deploys leak their roots; the age limit spares concurrent deploys.
  ^sudo find /nix/var/nix/gcroots -mindepth 1 -maxdepth 1 -name 'dotfiles-*' -mmin +60 -not -path ($root | path dirname) -exec rm -rf -- '{}' +
  ^sudo /nix/var/nix/profiles/default/bin/nix-env --profile /nix/var/nix/profiles/default --delete-generations $"+($generations_to_keep)"
  ^$nh clean user --keep $generations_to_keep --keep-one --no-gcroots
}

def main [] {
  error make {msg: 'Use prepare or activate via apply-remote.'}
}
