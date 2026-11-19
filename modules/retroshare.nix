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
      # Keep the index DB where the running service already has it, so a
      # rebuild doesn't trigger a full rescan of both folders.
      dataDir = "/home/sid/.config/syncthing";
      configDir = "/home/sid/.config/syncthing";
      overrideDevices = false;
      overrideFolders = false;
      openDefaultPorts = true;

      # prometheus is gone; karuppu is the peer. A Syncthing device ID is
      # derived from that install's own key, so a reinstall yields a new ID and
      # the old entry must be replaced, not renamed.
      settings = {
        devices = {
          "karuppu" = {
            id = "XLJ6C6N-ZLGPWGV-MERE4QP-FHZF7C5-LOMXRDM-PJLD6YG-2HVUJ2W-HU2NGAW";
          };
        };
        folders = {
          "vks-vault" = {
            id = "vks-vault";
            path = "/home/sid/Obsidian/VKS Vault";
            devices = [ "karuppu" ];
            type = "sendreceive";
          };
          "vimwiki" = {
            id = "vimwiki";
            path = "/home/sid/vimwiki";
            devices = [ "karuppu" ];
            type = "sendreceive";
          };
        };
      };
    };
  };
}
