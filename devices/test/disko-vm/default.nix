# Throwaway host for trying disko in a VM. Delete it (and its flake entry)
# once the new-laptop flow is understood.
{ ... }:
{
  imports = [ ./disko.nix ];

  nixpkgs.hostPlatform = "x86_64-linux";
  networking.hostName = "disko-test";

  # No hardware-configuration.nix on purpose: disko generates fileSystems and
  # swapDevices, and the VM only needs its virtio drivers in the initrd.
  boot.initrd.availableKernelModules = [
    "virtio_pci"
    "virtio_blk"
    "ahci"
    "sd_mod"
  ];
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  users.users.sid = {
    isNormalUser = true;
    extraGroups = [ "wheel" ];
    initialPassword = "test"; # throwaway VM only
  };
  services.openssh.enable = true;

  system.stateVersion = "26.05";
}
