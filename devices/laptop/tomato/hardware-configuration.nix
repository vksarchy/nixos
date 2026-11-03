# PROVISIONAL: written from tomato's `lsblk -f` so the flake evaluates before
# the machine has this repo. Replace it by running this on tomato:
#   nixos-generate-config --show-hardware-config > devices/laptop/tomato/hardware-configuration.nix
{
  lib,
  modulesPath,
  ...
}:

{
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
  ];

  boot.initrd.availableKernelModules = [
    "ahci"
    "nvme"
    "xhci_pci"
    "usb_storage"
    "sd_mod"
  ];

  fileSystems."/" = {
    device = "/dev/disk/by-uuid/1549898b-3f7b-4e60-8d82-53d0613de7bd";
    fsType = "ext4";
  };

  fileSystems."/boot" = {
    device = "/dev/disk/by-uuid/32FD-7091";
    fsType = "vfat";
    options = [
      "fmask=0077"
      "dmask=0077"
    ];
  };

  swapDevices = [
    { device = "/dev/disk/by-uuid/e7c9b297-40cf-4e2b-8008-c7bd42fe383a"; }
  ];

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
}
