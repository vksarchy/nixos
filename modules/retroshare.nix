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

      # karuppu is gone; fedoran (Fedora desktop on that hardware) is the peer.
      # A Syncthing device ID is derived from that install's own key, so a
      # reinstall yields a new ID and the old entry must be replaced, not
      # renamed.
      settings = {
        devices = {
          "fedoran" = {
            id = "DJO6CSH-OGDPBRI-JPMQ4W4-LRY7RCL-Y7AGASV-6LDMZHP-BKGQZIE-SPFP2AV";
          };
        };
        folders = {
          "vks-vault" = {
            id = "vks-vault";
            path = "/home/sid/Obsidian/VKS Vault";
            devices = [ "fedoran" ];
            type = "sendreceive";
          };
          "vimwiki" = {
            id = "vimwiki";
            path = "/home/sid/vimwiki";
            devices = [ "fedoran" ];
            type = "sendreceive";
          };
        };
      };
    };
  };
}
