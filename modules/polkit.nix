{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  cfg = config.workstation.polkit;
in
{
  options.workstation.polkit.enable = lib.mkEnableOption "Enable polkit";

  config = lib.mkIf cfg.enable {

    # polkit_gnome is deliberately NOT in environment.systemPackages.  The
    # package ships etc/xdg/autostart/polkit-gnome-authentication-agent-1.desktop,
    # and systemd-xdg-autostart-generator turns that into a second user unit
    # (app-polkit\x2dgnome...@autostart.service) which races the explicit unit
    # below and dies with
    #   Cannot register authentication agent: ... An authentication agent
    #   already exists for the given subject
    # leaving a permanently failed unit in `systemctl --user --failed`.  The
    # agent has no user-facing binaries -- only libexec -- and the unit below
    # refers to ${pkgs.polkit_gnome} by store path, so nothing needs it on PATH.
    security.polkit.enable = true;

    security.polkit.extraConfig = ''
      polkit.addRule(function(action, subject) {
        if (action.id == "net.reactivated.fprint.device.enroll" &&
            subject.isInGroup("wheel")) {
          return polkit.Result.YES;
        }
      });

      polkit.addRule(function(action, subject) {
        if (action.id == "org.freedesktop.systemd1.manage-units" &&
            action.lookup("unit") == "kanata-main.service" &&
            subject.user == "sid") {
          return polkit.Result.YES;
        }
      });

      polkit.addRule(function(action, subject) {
        if (action.id == "org.freedesktop.policykit.exec" &&
            subject.user == "sid") {
          var cmd = action.lookup("command_line") || "";
          if (cmd.indexOf("kanata-switch") !== -1) {
            return polkit.Result.YES;
          }
        }
      });
    '';

    systemd.user.services.polkit-gnome-authentication-agent-1 = {
      description = "polkit-gnome-authentication-agent-1";
      wantedBy = [ "graphical-session.target" ];
      wants = [ "graphical-session.target" ];
      after = [ "graphical-session.target" ];
      serviceConfig = {
        Type = "simple";
        ExecStart = "${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1";
        Restart = "on-failure";
        RestartSec = 1;
        TimeoutStopSec = 10;
      };
    };
  };
}
