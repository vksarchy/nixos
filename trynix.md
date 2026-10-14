# Try Nix 

Your media.nix pattern is the beginner form of the idiom, and modules/packages.nix is full of clusters still sitting in three flat lists (toolsPackages, devPackages, appsPackages). Those are the quarry. Here are the groups worth carving out, ordered so each one teaches you something the previous didn't.

1. workstation.sysmon — system inspection

htop inxi fastfetch dysk lsof psmisc systemctl-tui isd systemd-manager-tui

You're carrying three systemd TUIs. Instead of three bools, make one option with a real type:

systemdTui = lib.mkOption {
  type = lib.types.enum [ "systemctl-tui" "isd" "systemd-manager-tui" "none" ];
  default = "isd";
  description = "Which systemd TUI to install.";
};

Teaches: lib.mkOption with types.enum, and lib.optionals (cfg.systemdTui != "none") [ pkgs.${cfg.systemdTui} ] — string interpolation into pkgs.

2. workstation.keyboard.firmware — Vial/Via

vial via

This one is not just packages, which is the point. I checked: pkgs.vial ships etc/udev/rules.d/59-vial.rules, so without udev rules it can't talk to your board unless you're root:

config = lib.mkIf cfg.enable {
  environment.systemPackages = lib.optionals cfg.vial [ pkgs.vial ];
  services.udev.packages = lib.optionals cfg.vial [ pkgs.vial ];
};

Teaches: a module setting more than one NixOS option, and that packages carry system integration with them. Natural sibling to your modules/kanata/.

3. workstation.diagnostics — disk & hardware

smartmontools parted usbutils pciutils ventoy file

ventoy is why nixpkgs.config.permittedInsecurePackages = [ "ventoy-1.1.17" ] is sitting at the top of packages.nix:…config, polluting global config for one optional app. Move it into the module, gated:

nixpkgs.config.permittedInsecurePackages = lib.optionals cfg.ventoy [ "ventoy-1.1.17" ];

Teaches: options are merged across modules, so a module can own its own exemptions — and the exemption disappears when you disable the app.

4. workstation.toys — terminal eye candy

cmatrix cbonsai genact ponysay cowsay cool-retro-term pay-respects

Seven options that are all identical is exactly where the media.nix pattern stops scaling. This is the best pure-syntax exercise in the list:

let
  toys = {
    cmatrix = pkgs.cmatrix;
    cbonsai = pkgs.cbonsai;
    genact  = pkgs.genact;
    # …
  };
in {
  options.workstation.toys = {
    enable = lib.mkEnableOption "Terminal eye candy";
  } // lib.mapAttrs (name: _: lib.mkEnableOption name // { default = true; }) toys;

  config = lib.mkIf cfg.enable {
    environment.systemPackages =
      lib.attrValues (lib.filterAttrs (name: _: cfg.${name}) toys);
  };
}

Teaches: lib.mapAttrs, lib.filterAttrs, lib.attrValues, // merging a generated attrset into a literal one. Once this clicks, you'll stop writing ++ lib.optionals chains by hand.

5. workstation.tui — terminal-first apps

lynx wiki-tui reddit-tui youtube-tui speedread superfile upiano cliamp

Same generated-options trick as #4, plus an escape hatch so you don't edit the module for every new toy:

extraPackages = lib.mkOption {
  type = lib.types.listOf lib.types.package;
  default = [ ];
};

Teaches: types.listOf types.package — the convention every real nixpkgs module offers.

6. workstation.focus — wellness

safeeyes blanket pomodoro

safeeyes is a daemon, not a command. Give it a systemd.user.services.safeeyes with wantedBy = [ "graphical-session.target" ].

Teaches: systemd.user.services, graphical-session ordering — your first module that runs something rather than installing it.

7. workstation.dev — split devPackages

rustup cargo rustlings / nodejs / python3 / gcc / terraform distrobox

Replace the single baseline.packages.dev bool with per-language toggles, and use lib.mkMerge of several lib.mkIf blocks so e.g. the Rust branch can also set direnv.

Teaches: lib.mkMerge, nested option trees, and types.submodule if you go further.

---

Two notes on the pattern you pasted, since you're practicing the writing: lib.mkEnableOption "X" // { default = true; } parses as lib.mkEnableOption ("X" // { default = true; }) only if // bound tighter than application — it doesn't, function application binds tightest, so your code is correct. And for a group where nearly everything defaults to true, consider enable defaulting the members instead: default = cfg.enable on each member reads better than repeating default = true.

Want me to scaffold one of these as a skeleton with the option block filled in and the config block left as a TODO, so you write the interesting half? #4 or #2 would give you the most new syntax per line.

✻ Crunched for 1m 44s · done 2:10 PM

───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
❯ scaffold #4 with the option block, leave config as TODO
─────────────────────────────────────────────────────────────

