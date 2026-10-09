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

    workstation = {
      profile.enable = true;

      stt.cleanup = false; # Disabled for speed; toggle to true if you want Wispr-style LLM cleanup via local Ollama
      stt.model = "large-v3-turbo-q5_0"; # 547MB, quantized large-v3-turbo — best accuracy/speed with Vulkan GPU

      books.enable = true;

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
        enable = false;
        # Literal path rather than config.age.secrets.surfshark-key.path,
        # because that secret is commented out below and referencing a
        # non-existent age.secrets entry breaks evaluation.
        privateKeyFile = "/run/agenix/surfshark-key";
        endpoint = "us-buf.prod.surfshark.com:51820";
        serverPublicKey = "156ry2sOmv+I9KYTy2jR4/BLTnPT+Qn+DoCNqOon1ys=";
        address = [ "10.14.0.2/16" ];
        dns = [
          "162.252.172.57"
          "149.154.159.92"
        ];
      };

      hermes = {
        model = "deepseek/deepseek-v4-flash";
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
    # Disabled until the .age files are rekeyed for this host.
    #
    # prometheus was reinstalled and got a new /etc/ssh/ssh_host_ed25519_key.
    # secrets/secrets.nix now carries that new key, but the existing .age files
    # are still encrypted to the OLD one, so this machine cannot decrypt them.
    # agenix decrypts at activation (not build) time, and the activation script
    # runs under `set -e`, so declaring an undecryptable secret makes
    # `nixos-rebuild switch` fail — a plain `build` still succeeds.
    #
    # To re-enable: on a machine holding the myUser key (or karuppu), run
    # `agenix --rekey` in secrets/, commit, then uncomment these and
    # workstation.backup above.
    # age.secrets.surfshark-key.file = ../../../secrets/surfshark-key.age;
    # age.secrets.anthropic-key = {
    #   file = ../../../secrets/anthropic-key.age;
    #   owner = "sid";
    #   mode = "0400";
    # };
    # age.secrets.deepseek-key = {
    #   file = ../../../secrets/deepseek-key.age;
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
