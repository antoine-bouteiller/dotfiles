{lib, ...}: {
  options.local.nixos.activation = lib.mkOption {
    type = lib.types.enum [
      "boot"
      "switch"
    ];
    # Staging keeps the running kernel and NVIDIA userspace driver in sync until reboot.
    default = "boot";
    description = "How `.#apply` and scheduled upgrades activate a new generation.";
  };
}
