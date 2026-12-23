{
  config,
  lib,
  ...
}:
let
  cfg = config.workstation.ssh;
in
{
  options.workstation.ssh.enable = lib.mkEnableOption "Default SSH configuration";
  config = lib.mkIf cfg.enable {
    services.openssh = {
      enable = true;
      ports = [ 22 ];
      settings = {
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
        PermitRootLogin = "no";
        AllowUsers = [ "sid" ];
      };
    };
    users.users."sid".openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFCDegudlss7m+Xuw8ejEjpvjkZ+Xo8lO6qWGS3sBTrY vks@tutamail.com"
      # omarchy -> tomato, added 2026-11-10
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINbKZqqHlIkwaLAzr0TjI1zN96N4QzPJKZpUy0Vz5e2d omarchy->tomato"
      # karuppu (this repo's desktop)
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOS5gIdzRRPn6oLCxKZ/R1hQqxzSbHfPENSG5Tz7r0zr sid@karuppu"
      # fedoran (Fedora desktop, replaced karuppu), added 2026-11-26
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIz4/LuFXTBA+LHKU2iMM391cgqVU2V0EXKEnUlmuqOD sid@fedoran"
    ];
    networking.firewall.allowedTCPPorts = [ 22 ];
  };
}
