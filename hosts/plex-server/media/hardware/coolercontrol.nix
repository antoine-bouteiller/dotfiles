_: let
  constants = import ../shared/constants.nix;
in {
  programs.coolercontrol.enable = true;

  # The kernel boots with ipv6.disable=1; a blank address skips the IPv6 bind attempt.
  systemd.services.coolercontrold.environment.CC_HOST_IP6 = "";

  local.media.coolercontrol = {
    port = constants.coolercontrol.port;
    auth = true;
  };
}
