{
  config,
  lib,
  ...
}:
let
  cfg = config.workstation.retroshare;
in
{
  options.workstation.retroshare.enable = lib.mkEnableOption "Syncthing RetroArch share & Vault sync";

  config = lib.mkIf cfg.enable {
    services.syncthing = {
      enable = true;
      user = "sid";
      group = "users";
      dataDir = "/home/sid/sync";
      configDir = "/home/sid/.config/syncthing";
      overrideDevices = false;
      overrideFolders = false;
      openDefaultPorts = true;

      # Note both folders are now left with prometheus as their only device,
      # so nothing actually syncs anywhere until a second device is added.
      # They stay declared because overrideFolders = false means Syncthing
      # keeps managing the existing folders either way, and re-adding a peer
      # is then one line.
      settings = {
        # karuppu's device entry is gone with the machine. A Syncthing device
        # ID is derived from that install's own key, so the old ID is dead even
        # if Syncthing is later installed on the same hardware under Windows --
        # that would need a freshly generated ID added here.
        devices = {
          "prometheus" = {
            id = "MYRWYBM-CXQZM3X-3O3QQIW-WPEMPGD-PGRY27U-GPONXF6-WK4QGXK-W4674QM";
          };
        };
        folders = {
          "vks-vault" = {
            id = "vks-vault";
            path = "/home/sid/Obsidian/VKS Vault";
            devices = [ "prometheus" ];
            type = "sendreceive";
          };
          "vimwiki" = {
            id = "vimwiki";
            path = "/home/sid/vimwiki";
            devices = [ "prometheus" ];
            type = "sendreceive";
          };
        };
      };
    };
  };
}
