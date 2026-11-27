{
  config,
  pkgs,
  inputs,
  ...
}:
{
  imports = [
    ./hardware-configuration.nix
    ../../../modules/profiles/workstation.nix
  ];

  config = {
    networking.hostName = "tomato";

    hardware.keyboard.qmk.enable = true;

    # Same zram tuning as prometheus and potato: swap anon pages out early
    # since zram has no seek cost, and no readahead since compressed pages
    # are stored one by one. The disk swap partition is the overflow.
    zramSwap = {
      enable = true;
      algorithm = "zstd";
      memoryPercent = 40;
      priority = 100;
    };
    boot.kernel.sysctl = {
      "vm.swappiness" = 180;
      "vm.page-cluster" = 0;
    };

    # No battery here either, so the charger alone covers load spikes and the
    # machine hard-cuts when it can't -- it did so at 08:24:51 on 2026-11-10,
    # mid `nh os switch`, with no shutdown sequence in the journal at all.
    # Same failure potato has, same remedy: builds one at a time at idle
    # priority, so a switch can never put all four cores under load.
    #
    # Unlike potato, the RAPL half of that fix does NOT transfer. Zen exposes
    # /sys/class/powercap/intel-rapl:0 with energy_uj only -- there are no
    # constraint_*_power_limit_uw files to write, so the package cannot be
    # capped from sysfs on this chip. Boost is the one power lever it has:
    # the acpi-cpufreq table tops out at 2.1 GHz (2100/1700/1400 MHz) and
    # everything above it, up to 3.7 GHz, is the boost range -- cores were
    # observed at 2.77 GHz under build load. Turning boost off holds the
    # package near its base draw without touching the governor.
    nix = {
      settings = {
        max-jobs = 1;
        cores = 2;
        max-substitution-jobs = 2;
      };
      daemonCPUSchedPolicy = "idle";
      daemonIOSchedClass = "idle";
    };
    systemd.tmpfiles.rules = [
      "w /sys/devices/system/cpu/cpufreq/boost - - - - 0"
    ];

    workstation = {
      profile.enable = true;

      stt = {
        cleanup = false;
        model = "base";
        keepWarm = true;
      };

      books.enable = true;
      comms.discord = false;
      diagnostics.enable = true;
      inkdrop.enable = true;
      oxwm.enable = true;

      # ── Jellyfin: stream ~/Videos to the phone and the TV over the LAN ──
      # Add the libraries in the web UI as /srv/media/videos/Movies (type
      # Movies), /srv/media/videos/Clips (type Home videos) and, once it
      # exists, /srv/media/videos/Shows (type Shows) -- not /home/sid/Videos,
      # which the service cannot see. See the header comment in
      # modules/jellyfin.nix for why, and `videos-tidy` to file downloads
      # into that layout.
      jellyfinServer = {
        enable = true;
        libraries.videos = "/home/sid/Videos";
        trustedSubnets = [
          "192.168.1.0/24" # home LAN
          "100.64.0.0/10" # tailnet (needs `tailscale up`; currently logged out)
          "fd7a:115c:a1e0::/48"
        ];
        # hardwareDecodingCodecs is left at the module default: `vainfo` here
        # (radeonsi, raven / Vega 8, VCN 1) reports exactly the same profiles
        # as prometheus's renoir -- H.264, HEVC Main/Main10, MPEG-2, VC-1 and
        # VP9 0/2 decode, no VP8, AV1 or HEVC range extensions.
      };

      # The rest of gaming.nix stays on (profile.full = true); it is only
      # Bottles that is unwanted here, so turn off that one flag rather than
      # the module.  Nothing else in the repo depends on it: gaming.nix adds
      # pkgs.bottles and nothing more, and the Wine prefixes it manages live
      # in ~/.local/share/bottles, which this does not touch.
      gaming.bottles = false;

      # Windows 11 guest, same declarative domain as prometheus (see
      # windows-vm.md). 4G rather than the 6G default: this box has ~6.7G of
      # RAM in total. Windows was installed unattended on 2026-11-12, so the
      # install ISO is no longer attached.
      virtualization.windowsVm = {
        enable = true;
        memoryMb = 4096;
        isoPath = null;
        guestToolsFromNixpkgs = true;
      };

      # ── Hermes: AI agent gateway ──
      # Reads its DeepSeek key from tomato's own agenix secret, declared at the
      # bottom of this file. Not the old hermes-env.age (now in
      # secrets/archive/): that one is encrypted to dropped hosts, so it can
      # neither be decrypted nor rekeyed from here.
      hermes = {
        enable = true;
        model = "deepseek/deepseek-v4-flash";
        environmentFiles = [ config.age.secrets.hermes-env.path ];

        # Grok reached through a local OpenAI-compatible proxy, same shape as
        # prometheus. Two things differ from that host's copy, both checked
        # here rather than inherited:
        #
        # `models` is just grok-4.7. `grok models` on this machine reports
        # that one and nothing else, so prometheus's list (grok-4.5,
        # grok-4.20, grok-4.20-reasoning, grok-4.3, grok-build-0.1) is stale
        # -- those names are gone from the account and would only surface in
        # Hermes as models that error on use. Re-run `grok models` and extend
        # this list when the account serves more.
        #
        # The port is NOT served by anything in this repo. pkgs.grok
        # (modules/ai.nix) is a TUI with no serve/proxy subcommand, so 8645
        # has to be brought up by hand -- nothing was listening when this was
        # added (connection refused), which costs nothing while it is down:
        # Hermes only dials base_url when a grok model is actually selected.
        customProviders = [
          {
            name = "Grok";
            base_url = "http://127.0.0.1:8645/v1";
            api_key = "anything";
            models = [ "grok-4.7" ];
          }
        ];
      };

      # Still off: the old surfshark-key.age (secrets/archive/) is encrypted
      # to dropped hosts only and cannot be rekeyed -- it needs a fresh
      # WireGuard key generated for tomato. Howcopy is likewise installed but
      # has no DeepSeek key here yet (the archived deepseek-key.age has the
      # same problem; the key itself is in the Hermes env file above).
      surfshark.enable = false;

      # Off while bandwidth is low: Zen and OnlyOffice would download gigabytes
      # of flatpak runtimes at first login. Firefox and Chromium are installed.
      flatpak.enable = false;

      # Off until the Doom setup here is rebuilt by hand. This also drops the
      # home-manager side (modules/emacs/hm.nix is gated on this option), so
      # the daemon, the doom-sync service and ~/.config/doom go with it.
      emacs.enable = false;
    };

    # ── Age secrets ──
    # Env-file form (DEEPSEEK_API_KEY=...) consumed by workstation.hermes.
    # Root reads it during activation to merge it into Hermes' .env, so the
    # 0400/sid ownership is only about keeping it out of other users' reach.
    age.secrets.hermes-env = {
      file = ../../../secrets/hermes-env-tomato.age;
      owner = "sid";
      mode = "0400";
    };

    # Break reminders; the module also starts it with the graphical session.
    services.safeeyes.enable = true;

    services.logind.settings.Login = {
      HandleLidSwitch = "suspend";
      HandleLidSwitchExternalPower = "suspend";
      HandleLidSwitchDocked = "ignore";
    };

    environment.systemPackages = with pkgs; [
      nix.doc
      corsix-th
      onedrive
      openttd
      net-tools
      fdupes
      pychess
      (callPackage ../../../pkgs/mov-cli.nix { })
      inputs.howcopy.packages.${stdenv.hostPlatform.system}.default

      # `ai` -- chat with a local Qwen3 1.7B in the terminal. llama-cpp itself
      # comes from baseline.packages.toolsExtra (modules/packages.nix); this is
      # only the launcher.
      #
      # CPU, not Vulkan: an llama-cpp overridden with vulkanSupport is *slower*
      # here -- 5.2 tok/s generated against 6.6 on the CPU backend, prompt
      # processing a wash -- because RADV RAVEN (Vega 8) has no matrix cores and
      # no integer dot product, and shares the CPU's memory bus anyway, so
      # offloading only adds copies. Hence no .override on the package.
      #
      # -c 4096 is the load-bearing flag: the model's trained context is 40960
      # and llama-cli takes that as its default, which wants ~4.5 GB of KV cache
      # -- more than this host has free. 4096 costs ~470 MB.
      #
      # 1.7B and not 4B: the 4B does fit (swap moved only ~120 MB) but generates
      # 3.3 tok/s, about two words a second. The ~1 GB GGUF lands in
      # ~/.cache/huggingface on first run and is reused offline afterwards.
      #
      # -rea off because Qwen3 is a reasoning model: left on, it spends a few
      # hundred tokens thinking before every answer, which at 7 tok/s is most of
      # a minute. `ai -rea on` turns it back on for one run, as later flags win.
      (writeShellScriptBin "ai" ''
        exec ${llama-cpp}/bin/llama-cli \
          -hf unsloth/Qwen3-1.7B-GGUF:Q4_K_M \
          -c 4096 \
          -rea off \
          "$@"
      '')

      # `aiq` -- the same model, built to be piped instead of talked to:
      # `git diff | aiq "one-line commit message for this diff"`. Everything
      # after the command name is the instruction; anything on stdin is appended
      # as the material to work on, so it also stands alone (`aiq "explain
      # mmap"`).
      #
      # llama-completion, not llama-cli: as of b11429 llama-cli always draws a
      # chat TUI -- an ASCII banner and a `> ` echo of the prompt, on *stdout*,
      # which --log-disable does not suppress -- so its output cannot be piped.
      # llama-completion is the same engine without the TUI. It needs --jinja
      # -cnv to apply Qwen3's chat template (llama-cli does that by default) and
      # -st to answer once and exit.
      #
      # It also ignores -rea off and --chat-template-kwargs, so thinking is
      # turned off with Qwen3's own `/no_think` marker in the prompt. That still
      # emits an empty <think></think> pair, which the sed strips along with the
      # trailing `[end of text]`, leaving just the answer on stdout.
      #
      # -c 4096 as above, which is the real limit on what you can pipe in:
      # roughly 3000 words, and prompt processing runs at ~40 tok/s, so a
      # 3000-token file costs about 80 seconds before the answer starts. Small
      # inputs -- a diff, a function, a paragraph -- are what this is for.
      (writeShellScriptBin "aiq" ''
        instruction="$*"
        if [ -t 0 ]; then
          prompt="$instruction /no_think"
        else
          prompt="$instruction /no_think

        $(cat)"
        fi
        printf '%s\n' "$prompt" | ${llama-cpp}/bin/llama-completion \
          -hf unsloth/Qwen3-1.7B-GGUF:Q4_K_M \
          -c 4096 \
          -n 512 \
          --jinja -cnv -st \
          --no-display-prompt \
          -co off \
          -f /dev/stdin 2>/dev/null \
          | sed -e '/<think>/,/<\/think>/d' \
                -e 's/ *\[end of text\]//' \
                -e '/^[[:space:]]*$/d'
      '')
    ];
  };
}
