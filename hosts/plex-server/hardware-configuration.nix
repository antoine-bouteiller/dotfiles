{
  config,
  lib,
  modulesPath,
  ...
}: let
  constants = import ./media/shared/constants.nix;
in {
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
  ];

  # Hardware
  boot.initrd.availableKernelModules = [
    "xhci_pci"
    "ahci"
    "usbhid"
    "usb_storage"
    "sd_mod"
  ];
  boot.initrd.kernelModules = [];
  boot.kernelModules = [
    "kvm-intel"
    "coretemp"
    "nct6775"
  ];
  boot.extraModulePackages = [];
  boot.kernelParams = [
    # A cold PCI reset power-cycles the board, which is suspected of hanging reboots.
    "reboot=pci,warm"
    # Keeps the last kernel messages in pstore, past the point where journald stops.
    "printk.always_kmsg_dump=1"
    # Lets the reboot watchdog reset the board if the kernel hangs while restarting.
    "watchdog.stop_on_reboot=0"
    "ipv6.disable=1"
  ];

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware.cpu.intel.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;

  # Filesystems
  fileSystems."/" = {
    device = "/dev/disk/by-uuid/e2766e63-46f5-4ddd-8bd6-36572d615226";
    fsType = "ext4";
  };

  fileSystems."/boot" = {
    device = "/dev/disk/by-uuid/18D5-EF75";
    fsType = "vfat";
    options = [
      "fmask=0077"
      "dmask=0077"
    ];
  };

  fileSystems.${constants.paths.mediaDir} = {
    device = "/dev/disk/by-uuid/8059153a-838e-4bfd-82aa-5831c1f5047a";
    fsType = "ext4";
  };

  fileSystems."/mnt/backup" = {
    device = "/dev/disk/by-uuid/20af820e-357e-49fe-a62c-38b6039bffc5";
    fsType = "ext4";
  };

  swapDevices = [
    {
      device = "/var/lib/swapfile";
      size = 4096;
      priority = 5;
    }
  ];

  networking.enableIPv6 = false;

  boot.kernel.sysctl = {
    # Smooth disk writeback on the single /mnt/media HDD so qBittorrent's
    # completion fsync() doesn't stall the daemon. Flush early and cap dirty
    # pages low → continuous writeback instead of one bursty flush at 100%.
    "vm.dirty_background_bytes" = 67108864; # 64 MiB
    "vm.dirty_bytes" = 268435456; # 256 MiB
  };
}
