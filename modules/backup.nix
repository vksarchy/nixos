{
  config,
  lib,
  ...
}:
let
  cfg = config.workstation.backup;
  jobName = "${config.networking.hostName}-home";
in
{
  options.workstation.backup = {
    enable = lib.mkEnableOption "Borg backup of /home/sid";

    repo = lib.mkOption {
      type = lib.types.str;
      description = "Borg repository URL, e.g. ssh://user@host:port/path";
    };

    paths = lib.mkOption {
      type = lib.types.either lib.types.str (lib.types.listOf lib.types.str);
      default = "/home/sid";
      description = "What to back up";
    };

    exclude = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "/home/sid/.cache"
        "/home/sid/.nix-defexpr"
        "/home/sid/.nix-profile"
        "/home/sid/.mozilla"
        "/home/sid/.pki"
        "/home/sid/.steam"
        "/home/sid/.terraform.d"
        "/home/sid/.var"
        # Large regenerable / game / package caches
        "/home/sid/.local"
        "/home/sid/.npm"
        "/home/sid/.paradoxinteractive"
        "/home/sid/.paradoxlauncher"
        "/home/sid/Videos"
        "/home/sid/Games"
        # Note: do not exclude all of Downloads here — hosts often list
        # /home/sid/Downloads/Epubs as an explicit path (excludes win over paths).
      ];
      description = "Borg exclude patterns";
    };

    startAt = lib.mkOption {
      type = lib.types.either lib.types.str (lib.types.listOf lib.types.str);
      # Midday: laptop more likely online than midnight
      default = "*-*-* 12:00:00";
      description = "systemd calendar expression; [ ] means manual only";
    };

    persistent = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "If true, catch up a missed timer after boot (important for laptops)";
    };

    passFile = lib.mkOption {
      # See the note on workstation.surfshark.privateKeyFile: a path with no
      # default is forced while config.assertions is still evaluating, which
      # pre-empts the assertion's message. null default plus a guarded
      # age.secrets declaration keeps the assertion first.
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = "agenix-encrypted borg passphrase for this host";
    };

    sshKey = lib.mkOption {
      type = lib.types.str;
      default = "/home/sid/.ssh/borg";
      description = "SSH key used to reach the borg repo";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.passFile != null;
        message = ''
          workstation.backup.enable is true but
          workstation.backup.passFile is not set. Point it at an
          agenix-encrypted borg passphrase for this host, created with
          `agenix -e <name>.age` in secrets/ and listed in
          secrets/secrets.nix, e.g.
          passFile = ../../../secrets/<name>.age;
        '';
      }
    ];

    # Guarded on passFile, like age.secrets."borg-pass" below: passCommand
    # interpolates that secret's path, so leaving the job defined when the
    # secret is not makes "attribute 'borg-pass' missing" pre-empt the
    # assertion above.
    services.borgbackup.jobs.${jobName} = lib.mkIf (cfg.passFile != null) {
      paths = cfg.paths;
      exclude = cfg.exclude;
      encryption.mode = "repokey";
      encryption.passCommand = "cat ${config.age.secrets."borg-pass".path}";
      # -F /dev/null: ignore broken world-writable HM ssh config
      # IdentitiesOnly: only the borg key (no agent spam)
      environment.BORG_RSH = "ssh -i ${cfg.sshKey} -F /dev/null -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new -o ServerAliveInterval=30 -o ServerAliveCountMax=6";
      repo = cfg.repo;
      compression = "auto,zstd";
      prune.keep = {
        daily = 7;
        weekly = 4;
        monthly = 3;
      };
      startAt = cfg.startAt;
    };

    # Catch up if the machine was off when the calendar fired.
    # nixpkgs borgbackup defaults Persistent=false — force override.
    systemd.timers."borgbackup-job-${jobName}" = lib.mkIf cfg.persistent {
      timerConfig.Persistent = lib.mkForce true;
    };

    age.secrets."borg-pass" = lib.mkIf (cfg.passFile != null) {
      file = cfg.passFile;
      owner = "sid";
      group = "users";
      mode = "0400";
    };
  };
}
