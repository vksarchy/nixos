{
  config,
  lib,
  ...
}:
let
  cfg = config.workstation.hermes;
in
{
  options.workstation.hermes = {
    enable = lib.mkEnableOption "Hermes AI agent gateway service";

    model = lib.mkOption {
      type = lib.types.str;
      default = "deepseek/deepseek-v4-pro";
      description = "Default LLM model for Hermes";
    };

    customProviders = lib.mkOption {
      type = lib.types.listOf lib.types.attrs;
      default = [ ];
      description = "Custom provider definitions (e.g., Grok proxy) added to settings.custom_providers";
    };

    addToCli = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Put hermes CLI on system PATH and share state with the gateway service";
    };

    container = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Run Hermes in an Ubuntu container (allows apt/pip installs by the agent)";
    };

    environmentFiles = lib.mkOption {
      # str, not path: these are runtime paths like /run/agenix/hermes-env.
      # types.path would try to copy them into the store at eval time.
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = lib.literalExpression "[ config.age.secrets.hermes-env.path ]";
      description = ''
        Env-format files (KEY=value per line) holding provider API keys.
        Hermes has no *_API_KEY_FILE support, so a key can only reach it as an
        environment variable. The upstream module merges these into
        $HERMES_HOME/.env during activation, and its merge script only *warns*
        on a path it cannot read — so a secret that agenix has not decrypted
        yet goes missing silently rather than failing the rebuild.
      '';
    };

    enableObsidianCron = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable the Nightly Dreaming cron job for Obsidian dream logs";
    };
  };

  config = lib.mkIf cfg.enable {
    # Hermes takes provider keys only as environment variables, and the
    # upstream .env merge merely warns on a file it cannot read, so an enable
    # with no environmentFiles produces a gateway that starts cleanly and
    # serves nothing. Fail the build instead.
    assertions = [
      {
        assertion = cfg.environmentFiles != [ ];
        message = ''
          workstation.hermes.enable is true but
          workstation.hermes.environmentFiles is empty. Hermes reads provider
          keys only from the environment, so without one the agent starts
          with no credentials and fails at request time. Set e.g.
          environmentFiles = [ config.age.secrets.hermes-env.path ];
          or set workstation.hermes.enable = false; on this host.
        '';
      }
    ];

    services.hermes-agent = {
      enable = true;
      addToSystemPackages = cfg.addToCli;
      settings.model.default = cfg.model;
      # Explicit provider, not inferred from the "vendor/model" string.
      # Without this, resolve_provider("auto") falls through to scanning
      # PROVIDER_REGISTRY alphabetically for a usable *_API_KEY env var —
      # anthropic sorts before deepseek, so an ANTHROPIC_API_KEY exported
      # into the shell (home/zsh.nix, agenix secret) silently wins over the
      # deepseek-prefixed model name and DEEPSEEK_API_KEY.
      settings.model.provider = builtins.elemAt (lib.splitString "/" cfg.model) 0;
      settings.custom_providers = cfg.customProviders;

      # Run as the interactive user so it can access ~/Obsidian, ~/vimwiki, etc.
      user = "sid";
      group = "users";
      createUser = false;

      # Include messaging deps for Discord support
      extraDependencyGroups = [
        "messaging"
        "anthropic"
      ];

      container.enable = cfg.container;
      container.hostUsers = lib.optionals cfg.container [ "sid" ];

      # Env files with API keys. Previously hardcoded to /home/sid/.hermes/.env,
      # which never existed — HERMES_HOME is /var/lib/hermes/.hermes — so the
      # merge silently skipped it and the gateway ran with no provider key.
      environmentFiles = cfg.environmentFiles;

      # Default-deny gateway access. Authorized Discord users are listed in
      # DISCORD_ALLOWED_USERS inside ~/.hermes/.env (kept out of this repo).
      environment.GATEWAY_ALLOW_ALL_USERS = "false";
    };
  };
}
