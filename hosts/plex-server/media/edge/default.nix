{...}: {
  imports = [
    ./adguard
    ./caddy.nix
    ./cloudflared.nix
    ./tailscale.nix
  ];
}
