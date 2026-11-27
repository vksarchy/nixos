# Hand-written, NOT the raw output of `nixos-generate-config`.
#
# The generated file identifies filesystems by UUID, which is a problem for a
# machine that is installed *from* this repo: the UUIDs do not exist until
# mkfs has run, so the flake could not evaluate (and CI could not check this
# host) before the install. Worse, a UUID that is wrong by one digit gives a
# boot that drops to emergency mode with no useful message.
#
# So this file keys off partition *labels* instead:
#
#   label BOOT   vfat, 2 GiB   -> /boot   (ESP)
#   label nixos  ext4, rest    -> /
#
# Labels are set by mkfs, so they are known in advance and survive a
# reinstall as long as the same two commands are used.
#
# WHICH INSTALL PATH YOU TOOK DECIDES WHETHER THIS FILE SURVIVES:
#
#   * Appendix A of INSTALL-KARUPPU.md (minimal ISO, partition by hand) formats
#     the disk with exactly those two labels, so this file is already correct
#     and nothing needs editing.
#   * The main path (§3-§6, graphical installer) lets Calamares partition, which
#     does not set those labels. §6 therefore overwrites this whole file with
#     the installer's own UUID-based one. That is fine and expected -- the
#     installer knows the real UUIDs. The labels above stop mattering at that
#     point; the value of this file was letting the flake evaluate, and CI check
#     this host, before the disk existed at all.
#
# Either way, compare the kernel module lists below against
# `nixos-generate-config --show-hardware-config` on the running machine and
# add anything missing (an HBA, a RAID controller, a non-AHCI SATA bridge).
# The set here is the generic one for an AMD desktop booting off NVMe or SATA.
{
  config,
  lib,
  modulesPath,
  ...
}:

{
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
  ];

  boot.initrd.availableKernelModules = [
    "nvme" # NVMe SSD
    "xhci_pci" # USB 3 controller, needed for a USB keyboard at the LUKS/initrd prompt
    "ahci" # SATA, in case root ever moves to a 2.5" disk
    "usbhid" # USB keyboard in initrd
    "usb_storage"
    "sd_mod"
    "sr_mod" # optical drive, harmless if absent
  ];
  boot.initrd.kernelModules = [ ];
  boot.kernelModules = [ "kvm-amd" ];
  boot.extraModulePackages = [ ];

  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    fsType = "ext4";
  };

  fileSystems."/boot" = {
    device = "/dev/disk/by-label/BOOT";
    fsType = "vfat";
    # The ESP holds unencrypted kernels and initrds; 0077 keeps them readable
    # only by root instead of world-readable, which is what vfat defaults to.
    options = [
      "fmask=0077"
      "dmask=0077"
    ];
  };

  # No swap partition in this layout. Swap is zram + a root swapfile, both
  # declared in ./default.nix -- leave swapDevices alone in this file.
  #
  # Do not add a by-uuid swap entry here "just in case": a swapDevices entry
  # for a device that never appears makes systemd block on the .device unit
  # and then drop to emergency mode. That exact mistake cost prometheus a
  # boot (its device file, now only in git history, had the full story).
  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware.cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
}
