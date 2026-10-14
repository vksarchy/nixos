{
  config,
  pkgs,
  ...
}:
{
  imports = [
    ./hardware-configuration.nix
    ../../../modules/profiles/workstation.nix
  ];

  config = {
    networking.hostName = "prometheus";

    # ── Realtek RTL8852BE WiFi fix ──
    # Disable PCIe ASPM L1 + clock request to prevent rtw89_hw_scan_offload -110
    # timeouts (firmware can't wake from deep PS in time for scan commands).
    boot.extraModprobeConfig = ''
      options rtw89_pci disable_aspm_l1=y disable_clkreq=y
      options rtw89_core disable_ps_mode=y
    '';
    networking.networkmanager.wifi.powersave = false;

    # ── AMD eDP panel self-refresh (PSR) freeze fix ──
    # Barcelo / DCN 2.1 deadlocks in the DMCUB display microcontroller when the
    # panel enters self-refresh: the kernel logs
    #   amdgpu [drm] *ERROR* dc_dmub_srv_log_diagnostic_data: DMCUB error
    # and page flips stop completing. A fully static fullscreen surface is the
    # ideal trigger, so the lockscreen is what hits it: noctalia's log showed
    # eglSwapBuffers blocking for 39s and renderScene for 50s while locked,
    # which reads as a hung lockscreen. Auth itself is fine (PAM service
    # "login" succeeds); it is only the display that stalls.
    # DC_DISABLE_PSR = 0x10 covers both PSR v1 and PSR-SU (see enum
    # DC_DEBUG_MASK in drivers/gpu/drm/amd/include/amd_shared.h). Panel Replay
    # (0x400) is DCN 3.1.4+, so it does not apply here.
    boot.kernelParams = [ "amdgpu.dcdebugmask=0x10" ];

    hardware.cpu.amd.updateMicrocode = true;
    hardware.keyboard.qmk.enable = true;

    # Corne v4 (foostan / Vial): keep USB fully powered.
    # Logs show repeated error -71 / disconnects; autosuspend and brownouts make freezes worse.
    services.udev.extraRules = ''
      # foostan Corne v4 — disable USB autosuspend
      ACTION=="add", SUBSYSTEM=="usb", ATTR{idVendor}=="4653", ATTR{idProduct}=="0004", TEST=="power/control", ATTR{power/control}="on"
      ACTION=="add", SUBSYSTEM=="usb", ATTR{idVendor}=="4653", ATTR{idProduct}=="0004", TEST=="power/autosuspend", ATTR{power/autosuspend}="-1"
      ACTION=="add", SUBSYSTEM=="usb", ATTR{idVendor}=="4653", ATTR{idProduct}=="0004", TEST=="power/wakeup", ATTR{power/wakeup}="enabled"
    '';

    # Local Ollama for STT cleanup (see modules/stt.nix). CPU is plenty for a 3B
    # model on short dictation. For AMD GPU accel set acceleration = "rocm"
    # (may need HSA_OVERRIDE_GFX_VERSION for this APU).
    services.ollama = {
      enable = true;
      loadModels = [ "qwen2.5:3b" ];
    };

    # AMD GPU + Vulkan support
    hardware.graphics = {
      enable = true;
      enable32Bit = true;
      extraPackages = with pkgs; [
        vulkan-tools
        rocmPackages.clr
      ];
    };

    # ── Swap: large games OOM-killing the whole Bottles chain ──
    # This host ran with zero swap on 14.4 GiB of usable RAM (1 GiB is already
    # carved out as iGPU VRAM, and amdgpu can pull ~7.4 GiB more through GTT).
    # Europa Universalis V under Bottles grows to ~8.3 GiB anon RSS, which was
    # enough to trip a global OOM twice in three minutes:
    #   Out of memory: Killed process 40160 (MainThread)
    #     total-vm:12083024kB, anon-rss:8332904kB, oom_score_adj:200
    # Everything under user@.service inherits DefaultOOMScoreAdjust=200, so the
    # game is always the first victim picked, and when MainThread dies the
    # wineserver chain collapses and takes the Bottles UI down with it — which
    # is why "the game closed and Bottles died too" looked like one crash.
    #
    # No swap partition exists on this disk (see hardware-configuration.nix for
    # the layout), so: zram first for hot compressible pages, then a swapfile on
    # root as real overflow capacity. Both are needed — zram adds no net
    # capacity on its own, it only trades CPU for RAM.
    zramSwap = {
      enable = true;
      algorithm = "zstd";
      memoryPercent = 40; # ~5.8 GiB compressed capacity, ~2 GiB real RAM cost
      priority = 100; # drained before the disk swapfile
    };

    swapDevices = [
      {
        device = "/var/lib/swapfile";
        size = 16 * 1024; # MiB, on a root fs with ~79 GiB free
        priority = 10;
      }
    ];

    # Default swappiness=60 is tuned for spinning disks. zram has no seek cost,
    # so evict anon pages early rather than waiting for a reclaim emergency, and
    # skip swap readahead (page-cluster=0) since compressed pages are per-page.
    # watermark_* keep a larger free reserve so a fast allocation spike by the
    # game has room to land instead of going straight to the OOM killer.
    boot.kernel.sysctl = {
      "vm.swappiness" = 180;
      "vm.page-cluster" = 0;
      "vm.watermark_boost_factor" = 0;
      "vm.watermark_scale_factor" = 125;
    };

    workstation = {
      profile.enable = true;

      stt.cleanup = false; # Disabled for speed; toggle to true if you want Wispr-style LLM cleanup via local Ollama
      # 148MB. The old large-v3-turbo-q5_0 was picked for "accuracy/speed with
      # Vulkan GPU", but whisper-cpp here has no Vulkan backend (the
      # vulkanSupport override was a silent no-op), so it ran large on the CPU:
      # 7.3s for an 11s clip. base.en + the resident whisper-server does the
      # same clip in 0.7s, and ~0.5s for a typical utterance, with no
      # noticeable accuracy loss on dictation.
      stt.model = "base";
      stt.keepWarm = true; # keep the model in RAM (~120MB) so a keypress is instant

      books.enable = true;

      # ── Jellyfin: watch the video library on the phone ──
      # Not in the profile: only this host has the library on it, and an open
      # media server is not something every workstation should run.
      jellyfinServer = {
        enable = true;
        # Add this as /srv/media/videos in the web UI, not /home/sid/Videos --
        # see the header comment in modules/jellyfin.nix for why.
        libraries.videos = "/home/sid/Videos";
        trustedSubnets = [
          "192.168.1.0/24" # home LAN
          "100.64.0.0/10" # tailnet (needs `tailscale up`; currently logged out)
          "fd7a:115c:a1e0::/48"
        ];
      };

      # ── Windows 11 guest ──
      # Defined declaratively (UEFI Secure Boot + TPM 2.0, SATA/e1000e so the
      # installer needs no injected drivers). The module creates the domain
      # and an empty sparse qcow2; installing Windows into it is interactive
      # and happens once, by hand, in virt-manager.
      #
      # Opt-in per machine rather than via the profile: the guest wants ~30G
      # of disk once installed, and / on this box is already at 80%.
      virtualization.windowsVm = {
        enable = true;
        # Null now that Windows is installed: the install ISO was deleted to
        # reclaim 9G. Set this to an ISO path only while installing -- libvirt
        # refuses to start a domain whose cdrom <source> points at a file that
        # is not there, so a stale path here bricks VM startup.
        isoPath = null;
        # Null now that the QXL display driver is installed in the guest and
        # the 837M ISO has been deleted. Needed again only if a Windows
        # feature update resets the display adapter back to the Basic Display
        # Adapter -- then either re-download it here, or flip
        # guestToolsFromNixpkgs so Nix supplies the image instead.
        guestToolsIsoPath = null;
      };

      backup = {
        # Needs an agenix-decrypted borg passphrase (passFile). Blocked until
        # the secrets are rekeyed for this host's new SSH key — see the age
        # secrets block below.
        enable = false;
        # BorgBase repo — URL from borgbase.com repo page
        repo = "ssh://q93e746c@q93e746c.repo.borgbase.com/./repo";
        # Books only
        paths = [ "/home/sid/Downloads/Epubs" ];
        exclude = [ ];
        passFile = ../../../secrets/borg.borgbase.age;
        # Midday + Persistent (module default) — better for a laptop than midnight
        startAt = "*-*-* 12:00:00";
      };

      surfshark = {
        enable = true;
        privateKeyFile = config.age.secrets.surfshark-key.path;
        endpoint = "sg-sng.prod.surfshark.com:51820";
        serverPublicKey = "MGfgkhJsMVMTO33h1wr76+z6gQr/93VcGdClfbaPsnU=";
        address = [ "10.14.0.2/16" ];
        dns = [
          "162.252.172.57"
          "149.154.159.92"
        ];
      };

      hermes = {
        model = "deepseek/deepseek-v4-flash";
        # DEEPSEEK_API_KEY reaches the gateway only through this file.
        environmentFiles = [ config.age.secrets.hermes-env.path ];
        customProviders = [
          {
            name = "Grok";
            base_url = "http://127.0.0.1:8645/v1";
            api_key = "anything";
            models = [
              "grok-4.5"
              "grok-4.20"
              "grok-4.20-reasoning"
              "grok-4.3"
              "grok-build-0.1"
            ];
          }
        ];
      };
    };

    # ── Age secrets ──
    # hermes-env was created on 2026-10-12, encrypted to this host's
    # post-reinstall key, so it is live. The rest below are still the
    # pre-reinstall files and stay disabled until they are rekeyed.
    #
    # Env-file form (DEEPSEEK_API_KEY=...) consumed by workstation.hermes.
    # Root reads it during activation to merge it into Hermes' .env, so the
    # 0400/sid ownership is only about keeping it out of other users' reach.
    age.secrets.hermes-env = {
      file = ../../../secrets/hermes-env.age;
      owner = "sid";
      mode = "0400";
    };

    # surfshark-key was regenerated on 2026-10-13 with a fresh Surfshark
    # WireGuard key and re-encrypted to all four current keys (both host keys
    # plus both user keys), so it decrypts on this host again. The old
    # pre-reinstall file is kept as surfshark-key.age.old; karuppu picks the
    # new key up on its next rebuild.
    age.secrets.surfshark-key.file = ../../../secrets/surfshark-key.age;

    # Still disabled: anthropic-key is the pre-reinstall file, encrypted to the
    # OLD /etc/ssh/ssh_host_ed25519_key (prometheus was reinstalled and got a
    # new one), so this host cannot decrypt it. agenix decrypts at activation
    # rather than build time, and the activation script runs under `set -e`, so
    # declaring an undecryptable secret makes `nixos-rebuild switch` fail — a
    # plain `build` still succeeds.
    #
    # The myUser key is a recipient, so: on karuppu run `agenix --rekey` in
    # secrets/, commit, then uncomment this and workstation.backup above.
    # age.secrets.anthropic-key = {
    #   file = ../../../secrets/anthropic-key.age;
    #   owner = "sid";
    #   mode = "0400";
    # };

    # ThinkPad-specific: Turn off micmute LED at boot
    systemd.services.micmute-led-off = {
      description = "Turn off micmute LED at boot";
      wantedBy = [ "multi-user.target" ];
      after = [ "sysinit.target" ];
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${pkgs.bash}/bin/bash -c 'echo 0 > /sys/class/leds/platform::micmute/brightness || true'";
      };
    };

    # ── Lid close: suspend (swayidle before-sleep hook locks first) ──
    services.logind = {
      settings = {
        Login = {
          HandleLidSwitch = "suspend";
          HandleLidSwitchExternalPower = "suspend";
          HandleLidSwitchDocked = "ignore";
        };
      };
    };

    # ── Printing: HP over WiFi (CUPS + mDNS discovery) ──
    services.printing = {
      enable = true;
      drivers = [ pkgs.hplip ];
    };
    services.avahi = {
      enable = true;
      nssmdns4 = true;
      openFirewall = true;
    };

    # ── Extra system packages ──
    environment.systemPackages = with pkgs; [
      nix.doc
      system-config-printer
    ];
  };
}
