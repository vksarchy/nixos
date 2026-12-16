# Android ↔ NixOS USB file transfer (MTP via Android File Transfer, + ADB).
# For bulk/high-speed: enable USB debugging once, then `phone-pull` / `adb pull`.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.workstation.androidTransfer;
in
{
  options.workstation.androidTransfer.enable = lib.mkEnableOption "Android USB file transfer (MTP + ADB)";

  config = lib.mkIf cfg.enable {
    # MTP backend for desktop integration + libmtp udev rules + udisks2 + fuse
    services.gvfs.enable = true;

    # Allow non-owner access to FUSE mounts (yazi in another process, etc.)
    programs.fuse.userAllowOther = true;

    environment.systemPackages = with pkgs; [
      # CLI detection / low-level MTP tools
      libmtp
      # Reliable GUI + aft-mtp-mount CLI fallback
      android-file-transfer
      # ADB: usually more reliable and faster for bulk transfers than FUSE MTP
      android-tools
    ];
  };
}
