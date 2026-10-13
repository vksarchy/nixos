# NixOS configuration audit

**Repo:** `/home/sid/nixos` · **Branch:** `master` @ `b17a306` · **Audited:** 2026-10-12
**Method:** full recursive read of every `imports = [...]` chain, plus `nix eval` against the
evaluated configs of all three hosts (`config.services.*.enable` etc., `config.warnings`,
`config.assertions`). Read-only — nothing was edited, rebuilt or committed.

---

## 1. Entry point and shape

**Entry point:** `flake.nix` (there is no `/etc/nixos/configuration.nix` in play).

```
flake.nix
└── mkWorkstation { deviceModule }          → lib.nixosSystem, specialArgs = { inputs }
    ├── devices/<class>/<host>/default.nix
    │   ├── ./hardware-configuration.nix
    │   └── modules/profiles/workstation.nix   ← imports 29 feature modules
    ├── home-manager.nixosModules.home-manager
    ├── flatpaks.nixosModules.default
    ├── agenix.nixosModules.default
    ├── stylix.nixosModules.stylix
    ├── hermes-agent.nixosModules.default
    └── home-manager.users.sid.imports = baseHmImports
        ├── home/common.nix   home/zsh.nix   home/niri.nix
        ├── home/steam.nix    home/greyline.nix
        └── modules/emacs/hm.nix
```

`modules/profiles/workstation.nix` is the single aggregation point: it imports all 29 feature
modules unconditionally and switches them on with `lib.mkDefault`, gating the heavy ones behind
`workstation.profile.full`. `modules/nixvim.nix` additionally imports
`inputs.nixvim.nixosModules.nixvim` from inside the module (not from `flake.nix`).

**Nested modules reached, and their depth:**

| Depth | Files |
|---|---|
| 1 | `flake.nix` |
| 2 | `devices/{laptop/prometheus,desktop/karuppu,laptop/mactheus}/default.nix`, 5 HM modules |
| 3 | `devices/*/*/hardware-configuration.nix`, `modules/profiles/workstation.nix` |
| 4 | the 29 modules under `modules/` (incl. `modules/emacs/system.nix`, `modules/kanata/kanata.nix`) |
| 5 | `pkgs/future-cursor.nix`, `pkgs/zennotes/default.nix` (via `callPackage`) |

### Hosts, channel, architecture

| Flake attr | Role | CPU / notable hardware | Profile |
|---|---|---|---|
| `prometheus` | daily driver laptop | **Lenovo ThinkPad E16 Gen 1**, AMD Ryzen 5 7530U (Barcelo), 14 GiB RAM, Realtek RTL8852BE WiFi, Corne v4 keyboard | `full = true` |
| `karuppu` | desktop | AMD (`kvm-amd`), extra `/mnt/storage` ext4 | `full = true` |
| `mactheus` | secondary laptop | Intel (`kvm-intel`), Broadcom 43xx WiFi (Apple hardware) | `full = false` |

- **Channel:** `nixpkgs-unstable` (`github:nixos/nixpkgs/nixos-unstable`), locked at
  `e7439b6b14` / 2026-10-08. Evaluated version string: **`26.11.20261008.e7439b6` (Zokor)**.
- **Architecture:** `x86_64-linux` on all three (`system` is hardcoded once in `flake.nix:88`).
- **Kernel:** `pkgs.linuxPackages_latest` → **7.2.9** on all hosts (`modules/baseline.nix:36`).
- **`system.stateVersion`:** `25.05` (`modules/baseline.nix:124`); HM `stateVersion` `25.05`.
- Every input except `nixpkgs-unstable` itself `follows` it. Lock has 42 nodes with **exactly one
  nixpkgs and one home-manager** — enforced in CI by `scripts/ci/check-lock-dedup.py`.

---

## 2. Inventory

### 2.0 Flake inputs — all 13 are genuinely used

| Input | Locked | Imported as a module? | Used where |
|---|---|---|---|
| `nixpkgs-unstable` | 2026-10-08 | base | everywhere; also `programs.nixvim.nixpkgs.source` (`modules/nixvim.nix:39`) |
| `home-manager` | 2026-10-09 | ✅ `nixosModules.home-manager` | `flake.nix:112` |
| `noctalia` | 2026-10-09 | package only | `modules/niri.nix:36`, lock cmd in `home/niri.nix:18` |
| `ai-usagebar` | 2026-10-08 | package only | `modules/niri.nix:36` (backs the noctalia bar plugin) |
| `herdr` | 2026-10-09 | package only | `modules/packages.nix:14` |
| `agenix` | 2026-09-30 | ✅ `nixosModules.default` | `flake.nix:114`; CLI in `modules/packages.nix:12` |
| `llm-agents` | 2026-10-09 | package only | `modules/ai.nix:29` (`grok`) |
| `nixvim` | 2026-10-08 | ✅ `nixosModules.nixvim` | imported inside `modules/nixvim.nix:13` |
| `hermes-agent` | 2026-10-09 | ✅ `nixosModules.default` | `flake.nix:116`; configured in `modules/hermes.nix` |
| `nixard` | **2026-06-13** | package only | `modules/packages.nix:13` |
| `stylix` | 2026-10-02 | ✅ `nixosModules.stylix` | `flake.nix:115`; configured `modules/niri.nix:22`, `home/niri.nix:47` |
| `greyline` | 2026-09-25 | ✅ HM module | `home/greyline.nix:6` — **module imported, service `enable = false`** |
| `flatpaks` | 2026-10-05 | ✅ `nixosModules.default` | `flake.nix:113`; configured `modules/flatpak.nix` |

No unused inputs. `nixard` is the only stale pin (~4 months behind the rest).

### 2.1 Foundation — 21 items

| Item | File | Evaluated |
|---|---|---|
| `boot.loader.systemd-boot.enable` | `modules/baseline.nix:29` | ✅ true |
| `boot.loader.efi.canTouchEfiVariables` | `modules/baseline.nix:26` | ✅ true |
| `boot.kernelPackages = linuxPackages_latest` | `modules/baseline.nix:36` | ✅ 7.2.9 |
| `boot.kernelModules = [ "uvcvideo" ]` | `modules/baseline.nix:29` | ✅ |
| `boot.initrd.availableKernelModules`, `kvm-amd`/`kvm-intel` | each `hardware-configuration.nix` | ✅ |
| `hardware.enableAllFirmware` | `modules/baseline.nix:36` | ✅ true |
| `hardware.cpu.amd.updateMicrocode` | `devices/laptop/prometheus/default.nix:38`, `devices/desktop/karuppu/default.nix:15` | ✅ true |
| `hardware.cpu.intel.updateMicrocode` | `devices/laptop/mactheus/default.nix:14` | ✅ true |
| `nix.settings.experimental-features` | `modules/baseline.nix:16` | ✅ `nix-command flakes` |
| `nix.gc` (weekly, `--delete-older-than 7d`) | `modules/baseline.nix:36` | ✅ automatic |
| `nixpkgs.config.allowUnfree` | `modules/baseline.nix:21` | ✅ true |
| `nixpkgs.config.permittedInsecurePackages = [ "ventoy-1.1.17" ]` | `modules/packages.nix:132` | ✅ |
| `time.timeZone = "Asia/Kolkata"` | `modules/baseline.nix:42` | ✅ |
| `i18n.defaultLocale`, `console.{font,keyMap}` | `modules/baseline.nix:44` | ✅ |
| `users.users.sid` (zsh shell, 8 extraGroups) | `modules/baseline.nix:56-61` | ✅ |
| `fonts.*` (5 font pkgs, fontconfig defaults, `fontDir`) | `modules/baseline.nix:79` | ✅ |
| `programs.dconf` | `modules/baseline.nix:102` | ✅ true |
| `programs.zsh` + `environment.pathsToLink "/share/zsh"` | `modules/baseline.nix:104` | ✅ true |
| `system.stateVersion = "25.05"` | `modules/baseline.nix:124` | ✅ |
| AMD PSR freeze workaround `boot.kernelParams = [ "amdgpu.dcdebugmask=0x10" ]` | `devices/laptop/prometheus/default.nix:36` | ✅ present in `boot.kernelParams` |
| RTL8852BE `boot.extraModprobeConfig` + `networking.networkmanager.wifi.powersave = false` | `devices/laptop/prometheus/default.nix:18` | ✅ |
| `services.logind.settings.Login` lid handling (suspend/suspend/ignore) | `devices/laptop/prometheus/default.nix:222` | ✅ |
| `systemd.services.micmute-led-off` | `devices/laptop/prometheus/default.nix:211` | ✅ |
| Corne v4 USB autosuspend `services.udev.extraRules` | `devices/laptop/prometheus/default.nix:43` | ✅ |

### 2.2 Storage & state — 11 items

| Item | File | Evaluated |
|---|---|---|
| `fileSystems."/"`, `"/boot"` (ext4 + vfat) | each `hardware-configuration.nix` | ✅ |
| `fileSystems."/mnt/storage"` (karuppu only) | `devices/desktop/karuppu/hardware-configuration.nix:31` | ✅ |
| `swapDevices` — real partitions on karuppu/mactheus | their `hardware-configuration.nix` | ✅ |
| `swapDevices` — 16 GiB `/var/lib/swapfile` (prometheus) | `devices/laptop/prometheus/default.nix:91` | ✅ `["/var/lib/swapfile"]` |
| `zramSwap` (zstd, 40%, prio 100) — prometheus | `devices/laptop/prometheus/default.nix:84` | ✅ `services.zram-generator` active |
| `boot.kernel.sysctl` swap tuning (swappiness 180 etc.) | `devices/laptop/prometheus/default.nix:104` | ✅ |
| `services.fstrim` | nixpkgs default | ✅ true |
| `services.gvfs`, `services.udisks2`, `programs.fuse.userAllowOther` | `modules/android-transfer.nix:19` | ✅ true |
| `systemd.tmpfiles.rules` (`~/mnt/phone`) | `modules/android-transfer.nix:38` | ✅ |
| `workstation.backup` → `services.borgbackup.jobs` | `modules/backup.nix` | ❌ **`jobs == {}` on all 3 hosts** |
| `mount.storagebox` (Hetzner CIFS + `cifs-tune` unit) | `modules/storagebox.nix` | ❌ **module never imported** |

Storage tooling installed: `rclone`, `ocamlPackages.google-drive-ocamlfuse`, `dysk`, `parted`,
`smartmontools`, `cryptomator`, `trashy` (`modules/packages.nix`).

### 2.3 Security & secrets — 14 items

| Item | File | Evaluated |
|---|---|---|
| agenix module | `flake.nix:114` | ✅ |
| `age.secrets.hermes-env` (0400 sid) | `devices/laptop/prometheus/default.nix:185` | ✅ prometheus: `["hermes-env"]` |
| `age.secrets.surfshark-key`, `age.secrets.anthropic-key` | `devices/desktop/karuppu/default.nix:44` | ✅ karuppu: `["anthropic-key","surfshark-key"]` |
| mactheus secrets | — | ❌ `age.secrets == {}`; host key absent from `secrets/secrets.nix` |
| agenix recipient whitelist (5 secrets, 2 host + 2 user keys) | `secrets/secrets.nix` | n/a |
| `security.polkit` + 3 rules (fprint enroll, kanata unit, kanata exec) | `modules/polkit.nix:26` | ✅ true |
| `systemd.user.services.polkit-gnome-authentication-agent-1` | `modules/polkit.nix:55` | ✅ |
| `security.rtkit` | `modules/baseline.nix:119` | ✅ true |
| `security.sudo.extraRules` (NOPASSWD `kanata-switch`) | `modules/kanata/kanata.nix:148` | ✅; `wheelNeedsPassword` still true |
| `services.openssh` (no passwords, no root, `AllowUsers sid`, port 22) | `modules/ssh.nix:14` | ✅ true |
| `users.users.sid.openssh.authorizedKeys.keys` | `modules/ssh.nix:24` | ✅ 1 key |
| `services.pcscd` (yubikey) | `modules/baseline.nix:109` | ✅ true |
| `hardware.uinput` + kanata unit hardening (`CapabilityBoundingSet=""`, `MemoryDenyWriteExecute`, `ProtectProc=invisible`, seccomp) | `modules/kanata/kanata.nix:161`, `:117-146` | ✅ |
| `networking.firewall` | default | ✅ enabled; TCP `22 22000 27015 27036 27037 53317`, UDP `5353 10400 10401 21027 22000 27015 27036 53317` |

Security tooling: `lynis`, `cryptomator`, `whois`, `dig` (`modules/packages.nix`).

### 2.4 Deployment — 5 items

| Item | File |
|---|---|
| `mkWorkstation` host factory (3 outputs) | `flake.nix:101-141` |
| GitHub Actions `eval` job — matrix over all 3 hosts, `--no-update-lock-file` | `.github/workflows/ci.yml:51` |
| GitHub Actions `lock` job — `nix flake metadata` + one-nixpkgs check | `.github/workflows/ci.yml:75` |
| GitHub Actions `drift` job — weekly `nix flake update` + re-eval all hosts | `.github/workflows/ci.yml:97` |
| Rebuild aliases `nre` (`nh os switch`), `re`, `re-{prometheus,karuppu,mactheus}`, `ke`, `ae` | `home/zsh.nix:41-50` |

`nh` is in `systemPackages` (`modules/packages.nix:64`) but `programs.nh.enable` evaluates **false**.

### 2.5 Networking — 13 items

| Item | File | Evaluated |
|---|---|---|
| `networking.networkmanager` | `modules/baseline.nix:34` | ✅ true |
| `services.tailscale` | `modules/baseline.nix:109` | ✅ true; `useRoutingFeatures = "none"` |
| `workstation.surfshark` → `networking.wg-quick.interfaces.wg-surfshark` | `modules/surfshark.nix:52` | ✅ **karuppu only** (prometheus `enable = false`) |
| `workstation.localsend` (TCP+UDP 53317) | `modules/localsend.nix:14` | ✅ true |
| `workstation.retroshare` → `services.syncthing` (2 devices, 2 folders) | `modules/retroshare.nix:15` | ✅ prometheus + karuppu; ❌ mactheus |
| `services.avahi` (`nssmdns4`, `openFirewall`) | `devices/laptop/prometheus/default.nix:237` | ✅ prometheus only |
| `services.printing` + `hplip` | `devices/laptop/prometheus/default.nix:233` | ✅ prometheus only |
| `networking.firewall.allowedTCPPorts = [22]` | `modules/ssh.nix:27` | ✅ (redundant) |
| `hardware.bluetooth` (`powerOnBoot`, `Experimental`, `AutoEnable`) | `modules/baseline.nix:65` | ✅ true |
| `blueman` | `modules/packages.nix:35` | ✅ |
| HM `programs.ssh.matchBlocks` (`op`, `gp`, `prometheus`) | `home/common.nix:65` | ✅ |
| Marshall Woburn II A2DP-source-only wireplumber rule | `home/common.nix:96` → `config/wireplumber/51-woburn-a2dp.conf` | ✅ |
| `connect-woburn` / `disconnect-woburn` / `toggle-audio-sink` scripts | `home/common.nix:130-141` | ✅ |

### 2.6 Desktop & theming — 22 items

| Item | File | Evaluated |
|---|---|---|
| `programs.niri` | `modules/niri.nix:15` | ✅ true (`niri-26.04`) |
| `services.displayManager.ly` (matrix animation) + `defaultSession = "niri"` | `modules/niri.nix:47` | ✅ true |
| Noctalia shell package | `modules/niri.nix:36` | ✅ |
| `ai-usagebar` CLI (bar plugin backend) | `modules/niri.nix:36` | ✅ |
| `xwayland-satellite`, `swayimg`, `nemo`, `fuzzel`, `gpu-screen-recorder`, `wl-clipboard`, `mpvpaper`, `swayidle` | `modules/niri.nix:37-44` | ✅ |
| `stylix` (base16 tokyo-night-dark, BreezeX-RosePine cursor 24px, `autoEnable`) | `modules/niri.nix:22` | ✅ true, **22 targets**, polarity `either` |
| HM `stylix.targets.{gtk,qt}` with `autoEnable = false` | `home/niri.nix:47` | ✅ |
| `qt.enable` | `modules/niri.nix:17` | ✅ true |
| `xdg.portal` + `xdg-desktop-portal-gtk` | `modules/baseline.nix:121` | ✅ true |
| `workstation.universalClipboard` — Alt+C/Alt+V dispatcher (niri IPC → `wtype`) | `modules/clipboard.nix` + binds at `config/niri/config.laptop.kdl:227` | ✅ true |
| `workstation.kanata` — 4 layouts in `/etc/kanata`, mutable `current.kbd` symlink, `kanata-switch` | `modules/kanata/kanata.nix` | ✅ true, layout `colemak` |
| `hardware.keyboard.qmk` | `devices/laptop/prometheus/default.nix:39` | ✅ prometheus only |
| `hardware.graphics` + `enable32Bit` + `[vulkan-tools rocmPackages.clr]` | `devices/{laptop/prometheus,desktop/karuppu}/default.nix` | ✅ |
| HM `services.swayidle` — 180 s lock + before-sleep lock | `home/niri.nix:33` | ✅ true |
| HM `programs.kitty` (SauceCodePro NF 14, cursor trail) | `home/common.nix:52` | ✅ true |
| HM `programs.btop` (tokyo-night) | `home/common.nix:43` | ✅ true |
| HM `xdg.configFile` × 9 (starship, eza, fuzzel, fastfetch, mpv, yt-dlp, wireplumber, zathura, icon) | `home/common.nix:86` | ✅ |
| HM `xdg.configFile` × 4 (niri config + noctalia.kdl + ghostty + bar script) | `home/niri.nix:22` | ✅ |
| HM `xdg.desktopEntries` (WhatsApp, YouTube web apps) | `home/common.nix:105` | ✅ |
| HM `services.greyline` (world-map wallpaper) | `home/greyline.nix:12` | ❌ **`enable = false` on all hosts** |
| `future-cursors` local package | `pkgs/future-cursor.nix` via `modules/packages.nix:10` | ✅ |
| `services.libinput`, `services.upower`, `services.power-profiles-daemon` | `modules/baseline.nix:110-112` | ✅ true |
| `services.pipewire` (+`pulse`, +`alsa`) | `modules/baseline.nix:113` | ✅ true |

### 2.7 Development & editors — 12 items

| Item | File | Evaluated |
|---|---|---|
| `programs.nixvim` (viAlias, vimAlias, `nixpkgs.source` pinned to ours, wl-clipboard provider, ~386 lines of plugins/opts/keymaps) | `modules/nixvim.nix` | ✅ true |
| `environment.sessionVariables.{EDITOR,VISUAL} = "nvim"` | `modules/nixvim.nix:21` | ✅ |
| Doom Emacs — `emacs-pgtk` + all tree-sitter grammars, glib-wrapped for straight.el/vterm, pinned rev `bcfc0db`, version-stamped `doom sync` on activation | `modules/emacs/hm.nix` | ✅ `workstation.emacs.enable` true on all 3 |
| HM `services.emacs` (daemon, `startWithUserSession = "graphical"`, client) | `modules/emacs/hm.nix:87` | ✅ true |
| `~/.config/doom` → out-of-store symlink to `dotfiles/doom` | `modules/emacs/hm.nix:144` | ✅ |
| `programs.tmux` (vi mode, prefix `M-s`, 4 plugins, colemak panes, wl-copy) | `modules/tmux.nix:21` | ✅ true |
| `workstation.tmux.accent` override (Nord) | `devices/laptop/mactheus/default.nix:22` | ✅ mactheus only |
| `programs.yazi` (colemak `n/e/i/h`, mpv + OnlyOffice openers) | `modules/yazi.nix:16` | ✅ true |
| HM `programs.zsh` (completion, autosuggestion, syntax highlighting, oh-my-zsh, ~35 aliases, fzf widgets, auto-tmux per niri workspace) | `home/zsh.nix:10` | ✅ true |
| HM `programs.direnv` + `nix-direnv` | `home/zsh.nix:10` | ✅ true |
| HM `programs.git` (+ `gh auth git-credential` helper) and `programs.starship` | `home/common.nix:23`, `:39` | ✅ true |
| dev packages: `rustup nodejs python3 cargo gcc rustlings terraform distrobox` | `modules/packages.nix:74` | ✅ |
| `zennotes` local package (deb → autoPatchelf) | `pkgs/zennotes/default.nix` via `modules/zennotes.nix` | ✅ true |

### 2.8 Gaming — 9 items

| Item | File | Evaluated |
|---|---|---|
| `programs.steam` + `remotePlay.openFirewall` + `dedicatedServer.openFirewall` | `modules/gaming.nix:45` | ✅ all 3 hosts |
| `hardware.steam-hardware` | implied by `programs.steam` | ✅ true |
| `programs.gamemode` | `modules/gaming.nix:51` | ✅ prometheus/karuppu; ❌ mactheus |
| `lutris`, `bottles`, `mangohud`, `pokerth` | `modules/gaming.nix:57` | ✅ prometheus/karuppu; ❌ mactheus (all 4 off) |
| `vulkan-tools` | `modules/gaming.nix:60` | ✅ |
| `hardware.graphics.enable` / `.enable32Bit` | `modules/gaming.nix:53` | ✅ (also set per-device) |
| `gamescope` | `modules/packages.nix:102` | ✅ |
| tty1 gamescope big-picture session | `home/steam.nix:10` | ⚠️ `programs.bash.initExtra`, but login shell is zsh |
| prometheus swap/sysctl tuning for Europa Universalis V OOM | `devices/laptop/prometheus/default.nix:84-108` | ✅ |

### 2.9 Self-hosting — 5 items

| Item | File | Evaluated |
|---|---|---|
| `services.syncthing` (user `sid`, `~/sync`, vault + vimwiki, 2 peers) | `modules/retroshare.nix:15` | ✅ prometheus + karuppu |
| `services.hermes-agent` (gateway, runs as `sid`, `GATEWAY_ALLOW_ALL_USERS=false`, messaging+anthropic dep groups) | `modules/hermes.nix:57` | ✅ all 3 hosts |
| `komga` (server binary, desktop-installed) | `modules/books.nix:29` | ✅ prometheus only |
| `jellyfin-desktop` (client) | `modules/media.nix:19` | ❌ `jellyfin = false` in profile |
| Hetzner Storage Box CIFS mount | `modules/storagebox.nix` | ❌ never imported |

Retired-server secrets kept in `secrets/archive/`: forgejo, matrix, kavita, tuwunel, newt, wg0,
3 borg passphrases.

### 2.10 AI — 10 items

| Item | File | Evaluated |
|---|---|---|
| `services.ollama` + `loadModels = [ "qwen2.5:3b" ]` | `devices/laptop/prometheus/default.nix:53` | ✅ prometheus only |
| `workstation.stt` — whisper.cpp, `base.en`, resident `whisper-server`, greedy decode | `modules/stt.nix` | ✅ all 3; `keepWarm = true` on prometheus |
| `workstation.stt.cleanup` (Ollama LLM post-processing) | `devices/laptop/prometheus/default.nix:114` | ❌ false everywhere |
| `systemd.user.services.whisper-server`, `stt-unmute-mic` | `modules/stt.nix:312`, `:339` | ✅ |
| `workstation.hermes` — model `deepseek/deepseek-v4-flash`, explicit provider, Grok custom provider at `127.0.0.1:8645` | `devices/laptop/prometheus/default.nix:156` | ✅ prometheus |
| `grok` (xAI, via `llm-agents`) | `modules/ai.nix:29` | ✅ prometheus/karuppu |
| `code-cursor` | `modules/ai.nix:32` | ✅ prometheus/karuppu |
| `lmstudio` | `modules/ai.nix:35` | ❌ default false |
| `claude-code`, `opencode`, `shell-gpt`, `llama-cpp` | `modules/packages.nix:18`, `:104`, `:113`, `:55` | ✅ |
| `ANTHROPIC_API_KEY` export from `/run/agenix/anthropic-key` | `home/zsh.nix:100` | ⚠️ secret only declared on karuppu |

### 2.11 Other — 10 modules

| Item | File | Evaluated |
|---|---|---|
| `services.flatpak` (declarative-flatpak: zen-browser, Flatseal, OnlyOffice; weekly sync) | `modules/flatpak.nix` | ✅ all 3 |
| `workstation.books` — komga, calibre, foliate, zathura | `modules/books.nix` | ✅ **prometheus only** (profile never sets it) |
| `workstation.media` — picard, termusic, vlc, mpv (feishin/jellyfin off) | `modules/media.nix` | ✅ prometheus/karuppu |
| `workstation.office` — obsidian, gnome-calculator | `modules/office.nix` | ✅ prometheus/karuppu |
| `workstation.creative` — gimp, audacity, obs-studio | `modules/creative.nix` | ✅ prometheus/karuppu |
| `workstation.comms` — discord, telegram (element off, kotatogram off) | `modules/comms.nix` | ✅ prometheus/karuppu |
| `workstation.browser` — firefox + chromium wrapped with `--ignore-gpu-blocklist` | `modules/browser.nix` | ✅ prometheus/karuppu |
| `workstation.torrent` — qbittorrent | `modules/torrent.nix` | ✅ prometheus/karuppu |
| `workstation.virtualization` — `libvirtd` + `qemu.swtpm`, `virt-manager`, `spiceUSBRedirection`, `qemuGuest`, `spice-vdagentd` | `modules/virtualization.nix` | ✅ prometheus/karuppu |
| `workstation.androidTransfer` — go-mtpfs, libmtp, android-file-transfer, android-tools + 4 `phone-*` scripts | `modules/android-transfer.nix` | ✅ all 3 |
| `programs.chromium.extraOpts.BrowserThemeColor` | set implicitly by **stylix** | ✅ true (not declared in this repo) |

**Package counts (evaluated `environment.systemPackages` length):** prometheus 355, karuppu 345,
mactheus 313.

**Assertions:** 0 failing on all three hosts.

---

## 3. Problems

### P1 — No backups are running on any host *(highest impact)*

`nix eval` of `config.services.borgbackup.jobs` returns `{}` for **all three hosts**:

- `prometheus`: `workstation.backup.enable = false` (`devices/laptop/prometheus/default.nix:130`)
- `karuppu`, `mactheus`: never set `workstation.backup.*` at all, and the profile does not default it on

The blocker is documented in the repo itself: prometheus was reinstalled 2026-10-09 and got a new
`ssh_host_ed25519_key`, so the existing `.age` files are still encrypted to the old one.
`secrets/borg.prometheus.age` is worse — `secrets/secrets.nix:53-56` notes it is encrypted to a
*retired* key only, so no current host or user key can decrypt it and `agenix --rekey` will fail on
it.

Why this matters right now: `/` on prometheus is **79 % full (159 G used, 45 G free)**, and the
only replication of `~/Obsidian/VKS Vault` and `~/vimwiki` is Syncthing. Syncthing is sync, not
backup — a deletion or corruption propagates to karuppu within seconds. `modules/backup.nix` is
complete and well-written (repokey, prune 7/4/3, `Persistent=true` forced for laptops); it is
simply switched off.

### P2 — Deprecated / renamed options (4 real evaluation warnings per host + 2 in-repo nixpkgs deprecations)

Confirmed from `config.warnings`, identical on all three hosts:

| Warning | Location | Fix |
|---|---|---|
| `services.flatpak.forceRunOnActivation` **has been renamed to** `alwaysRunOnActivation` | `modules/flatpak.nix:73` (option) and `:96` (assignment) | rename both; evaluated `alwaysRunOnActivation` is `false` |
| HM `programs.ssh.matchBlocks` is **deprecated**, use `programs.ssh.settings` | `home/common.nix:65` | move the three blocks under `settings.matchBlocks` |
| HM `programs.ssh` default values will be removed — set `enableDefaultConfig = false` | `home/common.nix:63` | set it and re-declare wanted defaults under `settings."*"` |
| HM `services.swayidle.events` as a **list is deprecated**, use an attrset keyed by event name | `home/niri.nix:35` | `events.before-sleep.command = lockCmd;` |

Printed by nixpkgs during evaluation (not in `config.warnings`), both from this repo's own code:

| Warning | Location |
|---|---|
| `The xorg package set has been deprecated, 'xorg.libXi' has been renamed to 'libxi'` | `pkgs/zennotes/default.nix:43` (also `xorg.libxcb`, `xorg.libXtst`, and the `xorg.libX*` list on lines 41–42) |
| `'system' has been renamed to/replaced by 'stdenv.hostPlatform.system'` | `modules/packages.nix:13` (`${pkgs.system}`) and `modules/ai.nix:29` (`${pkgs.system}`) — note the *adjacent* lines already use `pkgs.stdenv.hostPlatform.system` correctly |

`stdenv.isLinux`/`stdenv.isDarwin` deprecations also appear at eval time but originate in a flake
input, not here.

### P3 — Declared but not effectively enabled / dead config

Ordered by how misleading each one is:

1. **`modules/storagebox.nix` is imported nowhere.** Verified by grepping every `.nix` in the tree:
   the only hit for the filename is the file itself. 81 lines of Hetzner CIFS mount, tuning unit and
   options that cannot take effect. Its default `credentialsFile = "/etc/nixos/smb-secrets"` also
   points at an unmanaged plaintext password file outside the repo — if this module is ever wired
   up as-is, that is a plaintext credential by design.
2. **Two non-existent groups in `users.users.sid.extraGroups`.** Evaluated
   `config.users.groups ? sound` → **false**, `? borg` → **false** (`modules/baseline.nix:56-61`).
   NixOS does not assert on unknown `extraGroups`, so these silently do nothing. `sound` was
   removed from nixpkgs years ago; `borg` presumably predates the current `modules/backup.nix`
   (which uses `services.borgbackup.jobs`, needing no group). `input` is also listed twice
   (`modules/baseline.nix:56` and `modules/kanata/kanata.nix:164`).
3. **`HOWCOPY_DEEPSEEK_API_KEY_FILE` points at a secret that no longer exists.**
   `home/zsh.nix:106` guards on `/run/agenix/deepseek-key`; the secret was archived as
   `secrets/archive/deepseek-key.pre-2026-10-12.age` and no host declares it.
   `secrets/secrets.nix:49` even says "howcopy is not installed on any host".
4. **`ANTHROPIC_API_KEY` is never set on the daily driver.** `home/zsh.nix:100` reads
   `/run/agenix/anthropic-key`, but that secret is declared only on karuppu — on prometheus the
   `age.secrets.anthropic-key` block is commented out (`devices/laptop/prometheus/default.nix:204`).
   So `claude-code` on prometheus has no key from this path.
5. **Dead polkit rule.** `modules/polkit.nix:30` grants `net.reactivated.fprint.device.enroll` to
   `wheel`, but `services.fprintd.enable` is **false** on all hosts.
6. **`home/steam.nix` can never fire.** It is in `baseHmImports` for all three hosts and installs a
   tty1 gamescope+Steam autostart via `programs.bash.initExtra` — but `users.users.sid.shell` is
   zsh, so the bash login path is not used. It also redundantly re-declares `home.username`,
   `home.homeDirectory`, `home.stateVersion` and `programs.home-manager.enable`, all already set in
   `home/common.nix`.
7. **greyline is fetched and imported but disabled.** `home/greyline.nix:12` has `enable = false`
   on every host; evaluated `services.greyline.enable` → **false**. The input, its lock entry and
   its HM module are all carried for nothing until you flip it.
8. **Ollama runs on prometheus for no consumer.** `services.ollama` is on with `qwen2.5:3b`
   preloaded (`devices/laptop/prometheus/default.nix:53`), but its only declared consumer is
   `workstation.stt.cleanup`, which is **false** (`:152`). This is the 14 GiB host with documented
   OOM kills and 79 % disk use; the model is ~2 GB on disk plus a resident service.
9. **Zathura config deployed where zathura is not installed.** `home/common.nix:101` writes
   `~/.config/zathura/zathurarc` on all three hosts, but `workstation.books.enable` is true only on
   prometheus — the profile never defaults `books` on, so karuppu and mactheus get the config and no
   binary.
10. **`modules/retroshare.nix` is not RetroShare.** It configures Syncthing; its option description
    reads `"Syncthing RetroArch share & Vault sync"` (RetroArch, in a module named retroshare, for
    an Obsidian vault). Pure naming debt, but it is the one module whose name tells you nothing
    true about it.

### P4 — Duplicated config that could be consolidated

| Duplication | Where | Note |
|---|---|---|
| `hardware.graphics.enable` + `.enable32Bit` | `modules/gaming.nix:53` **and** `devices/laptop/prometheus/default.nix:59` **and** `devices/desktop/karuppu/default.nix:18` | three sources for the same two booleans |
| `vulkan-tools` | `modules/gaming.nix:60` (systemPackages) **and** `hardware.graphics.extraPackages` on both AMD hosts | the `extraPackages` copy is also the **wrong option** — that list is for drivers/ICDs, `vulkan-tools` is a CLI and does nothing there |
| `environment.systemPackages = [ nix.doc ]` | all three device files | lift to `modules/baseline.nix` |
| `starship`, `direnv`, `oh-my-zsh` | `modules/packages.nix:32`, `:44`, `:65` **and** HM `programs.starship`/`programs.direnv`/`programs.zsh.oh-my-zsh` | two copies in the closure; HM's wrapper is the one actually used |
| `ripgrep` | `modules/nixvim.nix:19` **and** `modules/emacs/hm.nix:64` | |
| `shellcheck` | `modules/packages.nix:116` **and** `modules/emacs/hm.nix:79` | |
| `git` | `modules/packages.nix:25` **and** `modules/emacs/hm.nix:66` **and** HM `programs.git` | |
| `nerd-fonts.sauce-code-pro`, `nerd-fonts.geist-mono`, `alegreya` | `modules/baseline.nix:82-86` (`fonts.packages`) **and** `modules/emacs/hm.nix:74-75` | |
| `networking.firewall.allowedTCPPorts = [22]` | `modules/ssh.nix:27` | redundant with `services.openssh.openFirewall` (default true) |
| per-app toggle boilerplate — `mkEnableOption "X" // { default = true; }` + `lib.optionals cfg.x [ pkgs.x ]` | `books.nix`, `comms.nix`, `creative.nix`, `media.nix`, `office.nix`, `torrent.nix`, `browser.nix`, `gaming.nix` | 8 modules, same ~20-line shape. One `mkAppModule { name; apps = { gimp = pkgs.gimp; … }; }` helper would collapse all of them |
| rebuild aliases | `home/zsh.nix:46-50` | `re-karuppu`≡`ke`, `re-mactheus`≡`ae` |
| `home.username` / `homeDirectory` / `stateVersion` / `programs.home-manager.enable` | `home/common.nix:8-11,22` **and** `home/steam.nix:5-8` | identical values, so no conflict — just redundant |

### P5 — Secrets in plain text

**Good news, verified byte-for-byte:** every file under `secrets/` (including
`secrets/archive/matrix.env`, which lacks a `.age` suffix) begins with `age-encryption.org/v1`.
There is **no plaintext secret material in the repo.** A regex sweep for
`api_key|secret|password|token|private_key|BEGIN.*PRIVATE` across `.nix`, `.sh`, `.el`, `.toml`,
`.json`, `.conf`, `.kdl`, `.yml` and `.org` found no credential literals outside the items below.

Remaining issues, in order:

1. `secrets/borg.prometheus.age` is decryptable by **no current key** and referenced by nothing
   (`secrets/secrets.nix:53-56` says as much). It should be regenerated, not rekeyed.
2. **mactheus has no host key in `secrets/secrets.nix`**, so it can never read any secret. It
   currently declares none, so nothing breaks — but `workstation.hermes.enable` is true there, so
   the moment a secret is needed it fails at activation.
3. `modules/storagebox.nix:42` defaults `credentialsFile` to `/etc/nixos/smb-secrets`, i.e. a
   plaintext CIFS password outside Nix's management. Should be `config.age.secrets.*.path`.
4. `dotfiles/doom/lisp/pg-config.el:9,18,37` hardcode `postgres` / `postgres` for a localhost dev
   database. Harmless in itself; it is the only credential literal in the tree.
5. Repo-visible-but-not-secret identifiers, listed in case this repo is ever made public (the CI
   comment says it is private today, but `README.md` invites forking): Syncthing device IDs
   (`modules/retroshare.nix:26-32`), LAN IPs and SSH ports (`home/common.nix:65-80`), the
   authorized SSH key and email (`modules/ssh.nix:24`), all disk UUIDs, the BorgBase repo URL
   `ssh://q93e746c@q93e746c.repo.borgbase.com` (`devices/laptop/prometheus/default.nix:132`),
   and the Surfshark endpoints/server public keys.

### P6 — Boot and kernel exposure

1. **`boot.loader.systemd-boot.configurationLimit` is unset** (evaluates to `null` = unbounded).
   prometheus's ESP is **1022 MiB with 75 MiB used**; with `linuxPackages_latest` each generation is
   roughly 100–150 MiB of kernel + initrd, and `nix.gc` only prunes at 7 days. A busy week of
   rebuilds can fill the ESP, and on prometheus that ESP is shared with the Windows install on
   p3/p4. This is the single cheapest boot-safety fix in the repo.
2. **`boot.loader.systemd-boot.editor` is `true`** (the default). Anyone with physical access can
   press `e`, append `init=/bin/sh`, and get root without a password. On a laptop that leaves the
   house, `editor = false` costs nothing.
3. **`nix.optimise.automatic = false`** while `/` is 79 % full. Store hardlink dedup typically
   recovers several GB on a machine carrying two Electron-heavy app sets plus Steam.

### P7 — Smaller findings

| # | Finding | Evidence |
|---|---|---|
| 1 | **`comma` is installed but has no database.** `programs.nix-index.enable` evaluates **false**, so `,` fails until `nix-index` is run by hand | `modules/packages.nix:63` |
| 2 | **`nh` is installed but unconfigured.** `programs.nh.enable` → false, so no `NH_OS_FLAKE` (the `nre` alias has to pass `.#host` itself) and no `nh clean` timer | `modules/packages.nix:64`, `home/zsh.nix:41` |
| 3 | `services.fwupd` is **off on all hosts** — both a ThinkPad and a MacBook get UEFI/firmware updates through it | not declared |
| 4 | `services.thermald` is off on **mactheus**, the only Intel host, where it is the one that matters | not declared |
| 5 | mactheus has **no `hardware.graphics.extraPackages`**, so no `intel-media-driver`/VAAPI, while both AMD hosts get `rocmPackages.clr` | `devices/laptop/mactheus/default.nix` |
| 6 | `services.pcscd` is on "for yubikey" but **`programs.gnupg.agent.enable` and `programs.ssh.startAgent` are both false** — the agent that would use the key isn't running | `modules/baseline.nix:109` |
| 7 | No OOM protection on prometheus (`services.earlyoom` / `systemd.oomd` not configured) — the host whose own comments document two global OOM kills in three minutes | `devices/laptop/prometheus/default.nix:68-108` |
| 8 | `nixard` input pinned **2026-06-13**, ~4 months behind every other input | `flake.lock` |
| 9 | `nix.settings.substituters` is just `cache.nixos.org` — nothing for the 7 community flakes in use | `modules/baseline.nix` |
| 10 | HM `backupFileExtension = "backup"` — a stale `foo.backup` from a previous failed switch makes the next switch fail with a clobber error | `flake.nix:121` |
| 11 | `modules/kanata/kanata.nix:113` writes `config.users.groups.input.name or "input"` — the `or` is dead, the attribute always exists | cosmetic |

---

## 4. Recommended additions

Ranked by value-for-effort against **this** config. Snippets are written to drop into the existing
structure (`flake.nix` inputs → `mkWorkstation` modules list, or a `workstation.*` module).

### 1. Re-arm agenix, then turn Borg back on — effort **low–medium**, risk **low**

Not a new module, but it outranks every module below: it is the only item on this list that
prevents data loss, and the machinery is already written.

**Problem it solves:** P1 — zero active backups on any host, on a daily driver at 79 % disk with
only Syncthing standing between you and a propagated deletion.

```bash
# On karuppu (the only machine still holding the myUser private key):
cd ~/nixos/secrets
agenix --rekey                     # re-encrypts to prometheus's new host key + sidPrometheus
ssh-keyscan -t ed25519 mactheus    # then add the line to secrets/secrets.nix and rekey again
git commit -am "secrets: rekey for prometheus reinstall + add mactheus"
```

Then, in `devices/laptop/prometheus/default.nix`, flip the two blocks the comments already point at
and widen the scope beyond books:

```nix
workstation.backup = {
  enable = true;                       # was false
  repo = "ssh://q93e746c@q93e746c.repo.borgbase.com/./repo";
  paths = [
    "/home/sid/Obsidian"               # the vault Syncthing only *mirrors*
    "/home/sid/vimwiki"
    "/home/sid/Dev-Projects"
    "/home/sid/Downloads/Epubs"
  ];
  passFile = ../../../secrets/borg.borgbase.age;
  startAt = "*-*-* 12:00:00";
};

age.secrets.anthropic-key = {         # uncomment: also fixes P3.4
  file = ../../../secrets/anthropic-key.age;
  owner = "sid";
  mode = "0400";
};
```

`secrets/borg.prometheus.age` cannot be rekeyed (P5.1) — generate a fresh passphrase for it or
delete it. Risk: none to boot; an undecryptable `age.secrets` entry fails `switch` during
activation (not `build`), which is exactly the failure the current comments describe, so rekey
first and switch second.

### 2. `nix-index-database` — effort **low**, risk **none**

**Problem it solves:** P7.1 — you already ship `comma`, and it currently cannot work. Also replaces
the broken-under-flakes `command-not-found`.

```nix
# flake.nix
nix-index-database = {
  url = "github:nix-community/nix-index-database";
  inputs.nixpkgs.follows = "nixpkgs-unstable";
};

# flake.nix, mkWorkstation modules list
inputs.nix-index-database.nixosModules.nix-index

# modules/baseline.nix, inside config
programs.nix-index.enable = true;
programs.nix-index-database.comma.enable = true;   # then drop `comma` from modules/packages.nix
```

### 3. `programs.nh` + `configurationLimit` + `nix.optimise` — effort **low**, risk **low**

**Problem it solves:** P6.1 (unbounded ESP), P6.3 (79 % disk, no dedup), P7.2 (`nh` installed but
inert while `nre` already calls `nh os switch`).

```nix
# modules/baseline.nix, inside config
boot.loader.systemd-boot = {
  configurationLimit = 10;   # ~1.2 GiB worst case on a 1022 MiB ESP → pick 6 if you want headroom
  editor = false;            # P6.2: no init=/bin/sh at the boot menu
};

nix.optimise.automatic = true;

programs.nh = {
  enable = true;
  flake = "/home/sid/nixos";          # lets `nre` become just `nh os switch`
  clean = {
    enable = true;
    extraArgs = "--keep-since 7d --keep 5";
  };
};
nix.gc.automatic = false;             # nh clean replaces it — don't run both
```

Then drop `nh` from `modules/packages.nix:64`. Risk: `configurationLimit` prunes old boot entries,
so keep a count you are happy to roll back within; everything else is reversible.

### 4. `nixos-hardware` — effort **low**, risk **low–medium**

**Problem it solves:** prometheus is a **ThinkPad E16 Gen 1 (Ryzen 5 7530U)** carrying three
hand-written hardware workarounds (RTL8852BE ASPM, amdgpu PSR, micmute LED) and mactheus is Apple
hardware pulling `broadcom-43xx` by hand. nixos-hardware carries the maintained versions of exactly
this class of quirk, so upstream fixes arrive with a flake update instead of you re-deriving them.

```nix
# flake.nix
nixos-hardware.url = "github:NixOS/nixos-hardware";

# devices/laptop/prometheus/default.nix
imports = [
  ./hardware-configuration.nix
  ../../../modules/profiles/workstation.nix
  inputs.nixos-hardware.nixosModules.common-cpu-amd
  inputs.nixos-hardware.nixosModules.common-gpu-amd
  inputs.nixos-hardware.nixosModules.common-pc-laptop
  inputs.nixos-hardware.nixosModules.common-pc-laptop-ssd
];
```

The `common-*` profiles above are generic and safe. Check
`nix flake show github:NixOS/nixos-hardware` for a model-specific Lenovo attribute for the E16 Gen 1
and an `apple-*` one for mactheus before adding those — and when you do, re-check whether your three
workarounds are still needed rather than stacking them. Risk is medium only in that these profiles
touch kernel params and microcode; they do not change the bootloader or disk layout.

### 5. `jovian-nixos` — effort **medium**, risk **low**

**Problem it solves:** `home/steam.nix` is a hand-rolled tty1 gamescope big-picture autostart that
**cannot currently fire** (P3.6 — it hooks bash, your shell is zsh). Jovian does this properly as a
real session with a display-manager entry, Steam Deck UI, controller handling and session switching.

```nix
# flake.nix
jovian = {
  url = "github:Jovian-Experiments/Jovian-NixOS";
  inputs.nixpkgs.follows = "nixpkgs-unstable";
};

# a new modules/jovian.nix, wired into profiles/workstation.nix behind an option
jovian.steam = {
  enable = true;
  autoStart = false;              # keep ly + niri as the default session
  user = "sid";
  desktopSession = "niri";
};
```

Then delete `home/steam.nix` from `baseHmImports`. Risk: it adds a session, not a boot path; with
`autoStart = false` your niri session stays the default. Best fit on karuppu (desktop, TV output —
you already have a `toggle-monitor-tv` script).

### 6. `nix-gaming` — effort **low**, risk **low**

**Problem it solves:** prometheus's own comments document Europa Universalis V under Bottles
OOM-killing the whole wineserver chain, which you fixed with zram + a swapfile + aggressive
sysctl. `nix-gaming` adds the latency/scheduling half of that story plus maintained Proton builds,
so you stop hand-tuning `vm.watermark_*` per game.

```nix
# flake.nix
nix-gaming = {
  url = "github:fufexan/nix-gaming";
  inputs.nixpkgs.follows = "nixpkgs-unstable";
};

# modules/gaming.nix, inside config
imports = [ inputs.nix-gaming.nixosModules.platformOptimizations ];
programs.steam = {
  platformOptimizations.enable = true;
  extraCompatPackages = [ inputs.nix-gaming.packages.${pkgs.stdenv.hostPlatform.system}.proton-ge ];
};
```

Risk: `platformOptimizations` sets sysctls and limits — check it does not fight the
`vm.swappiness = 180` / `watermark_scale_factor = 125` tuning you deliberately chose on prometheus.

### 7. Finish the Tailscale setup you already have — effort **low**, risk **low**

**Problem it solves:** `services.tailscale.enable` is true on all three hosts but
`useRoutingFeatures = "none"`, so you have identity without reachability — and you still carry
hardcoded LAN IPs in `home/common.nix:65-80` plus a public-port-22 SSH setup.

```nix
# modules/baseline.nix, inside config
services.tailscale = {
  enable = true;
  useRoutingFeatures = "client";     # "both" on karuppu if you want it as an exit node
  extraUpFlags = [ "--ssh" ];        # then you can stop exposing :22 to the LAN
};
```

With Tailscale SSH working you can drop `networking.firewall.allowedTCPPorts = [ 22 ]`
(`modules/ssh.nix:27`, also P4) and replace the `prometheus` matchBlock's hardcoded `192.168.1.23`
with its tailnet name.

### 8. Move or drop `ollama` — effort **low**, risk **none**

**Problem it solves:** P3.8 — a resident model server plus ~2 GB of weights on the 14 GiB host with
documented OOM kills and 79 % disk use, serving a consumer (`stt.cleanup`) that is switched off.

Either turn it off on prometheus, or move it to karuppu and point prometheus at it over the tailnet:

```nix
# devices/desktop/karuppu/default.nix
services.ollama = {
  enable = true;
  acceleration = "rocm";                       # karuppu is a desktop AMD GPU, unlike the APU
  host = "0.0.0.0";                            # reachable over the tailnet only
  loadModels = [ "qwen2.5:3b" ];
};

# devices/laptop/prometheus/default.nix
services.ollama.enable = false;
workstation.stt = {
  cleanup = true;
  ollamaUrl = "http://karuppu:11434";          # the option already exists, modules/stt.nix:288
};
```

`modules/stt.nix` already exposes `ollamaUrl` and `cleanupModel`, so this needs no new code.

### 9. `disko` — effort **medium**, risk **high if applied to a live disk**

**Problem it solves:** your own `devices/laptop/prometheus/hardware-configuration.nix:27-34`
documents a reinstall where `nixos-generate-config` recorded a stale root UUID and a swap partition
that no longer existed, dropping the machine into emergency mode. Disko makes the partition layout
a declarative input instead of something you reverse-engineer afterwards.

```nix
# flake.nix
disko = { url = "github:nix-community/disko"; inputs.nixpkgs.follows = "nixpkgs-unstable"; };

# devices/laptop/prometheus/disk.nix — DECLARE ONLY, do not run disko against a live disk
disko.devices.disk.main = {
  device = "/dev/nvme0n1";
  content.type = "gpt";
  content.partitions = {
    ESP  = { size = "1G";  type = "EF00"; content = { type = "filesystem"; format = "vfat"; mountpoint = "/boot"; }; };
    root = { size = "100%";               content = { type = "filesystem"; format = "ext4"; mountpoint = "/"; }; };
  };
};
```

**Risk: `disko` formats disks.** Never run it against prometheus as-is — that disk also holds
Windows on p3/p4. The value here is for the *next* install; adopt it then, not now.

### 10. `immich` — effort **medium**, risk **low**, value **conditional**

**Problem it solves:** you have `scripts/phone-pull`, `phone-pull-seal-team`, a Hetzner Storage Box
module and `komga` — i.e. a manual media-off-the-phone pipeline. Immich on karuppu would make phone
photo backup automatic and give the Storage Box module an actual purpose.

```nix
# devices/desktop/karuppu/default.nix
services.immich = {
  enable = true;
  host = "0.0.0.0";                                 # tailnet-only
  mediaLocation = "/mnt/storage/immich";            # karuppu already has /mnt/storage
};
```

Only worth it if karuppu is on most of the time. Risk: a stateful Postgres + a large media
directory, so this is the one addition where you want the Borg job from #1 working **first**.

### 11. `lanzaboote` — effort **high**, risk **high (can break boot)**

**Problem it solves:** Secure Boot, which pairs with `editor = false` from #3 to make the physical-
access story coherent on a laptop that leaves the house.

```nix
# flake.nix
lanzaboote = { url = "github:nix-community/lanzaboote"; inputs.nixpkgs.follows = "nixpkgs-unstable"; };

# devices/laptop/prometheus/default.nix
imports = [ inputs.lanzaboote.nixosModules.lanzaboote ];
boot.loader.systemd-boot.enable = lib.mkForce false;
boot.lanzaboote = { enable = true; pkiBundle = "/var/lib/sbctl"; };
```

**Honest assessment: skip this for now.** It requires enrolling custom keys in UEFI on a machine
that dual-boots Windows off the same ESP — getting it wrong means neither OS boots, and Windows
BitLocker (if enabled) will demand its recovery key. Do #1 (working backups) before you ever touch it.

### 12. `devenv` — effort **low**, risk **none**, value **low today**

You already have `direnv` + `nix-direnv` and at least one project shell
(`pdfmd` via `direnv exec $HOME/Dev-Projects/pdftomd`, `home/zsh.nix:62`). `devenv` adds services
(Postgres, Redis) and language presets on top. Worth it only when a project needs a database
alongside the shell — `pg-config.el` suggests you run Postgres locally, so it may be closer than it
looks.

### Considered and rejected

| Module | Why not |
|---|---|
| **home-manager** | Already in use as a NixOS module with `useGlobalPkgs`, `useUserPackages`, 26 shared modules. |
| **sops-nix** | agenix is already wired in (5 secrets, recipient whitelist, archive discipline). Switching means rekeying everything for no functional gain. |
| **agenix** | Already in use. |
| **stylix** | Already in use — 22 targets, `tokyo-night-dark`, system-wide. |
| **nixvim** | Already in use — `programs.nixvim`, 386 lines, nixpkgs deduped to yours. |
| **flake-parts** | Pays for itself when a flake exports devShells, packages, overlays or multiple systems. Yours exports exactly three `nixosConfigurations` on one system from one 50-line helper; flake-parts would add indirection and nothing else. |
| **plasma-manager** | Requires Plasma. There is no KDE anywhere — niri + Noctalia + ly, with only `qt5ct` configs as a leftover. |
| **impermanence** | Both roots are plain ext4 with persistent `/home`; there is no tmpfs-on-root and no ZFS/btrfs snapshot story. Adopting it means redesigning all three hosts' storage, and your actual gap is backups (P1), not state hygiene. |
| **deploy-rs / colmena** | Three machines you physically sit at, each rebuilt with its own `re-*` alias; CI already covers "karuppu is broken and I'm not there". Colmena is the right pick *if* a machine ever becomes headless — it matches this module layout better than deploy-rs. |
| **simple-nixos-mailserver** | No mail anywhere in the config. The `secrets/archive/` matrix/forgejo/tuwunel files are from retired servers you deliberately stopped running. |
| **nextcloud** | Syncthing already covers the real need (vault + vimwiki across two hosts) with no server to maintain. Nextcloud would duplicate it and add a Postgres + PHP stack. |
| **home-assistant** | Nothing smart-home appears anywhere — no Zigbee, MQTT, ESPHome, or any device integration. |
| **ollama** | Not rejected — already enabled, but on the wrong host. See #8. |
| **nh** | Not rejected — already installed but unconfigured. See #3. |
| **tailscale** | Not rejected — already enabled but half-configured. See #7. |

---

## 5. Appendix — how the evaluated claims were checked

```bash
# Toplevel evaluates clean on all three hosts (CI does the same)
nix eval --no-write-lock-file .#nixosConfigurations.prometheus.config.system.build.toplevel.drvPath

# Enabled options per sector, warnings, failing assertions, groups, secrets
nix eval --impure --json --expr '
  let f = builtins.getFlake (toString /home/sid/nixos);
      c = f.nixosConfigurations.prometheus.config;
  in { warnings = c.warnings;
       failedAssertions = builtins.filter (a: !a.assertion) c.assertions;
       borgJobs = builtins.attrNames c.services.borgbackup.jobs;
       ageSecrets = builtins.attrNames c.age.secrets;
       soundGroupExists = c.users.groups ? sound;
       borgGroupExists = c.users.groups ? borg;
       nixIndex = c.programs.nix-index.enable;
       nh = c.programs.nh.enable;
       configurationLimit = c.boot.loader.systemd-boot.configurationLimit;
       optimise = c.nix.optimise.automatic;
       fwupd = c.services.fwupd.enable;
       fprintd = c.services.fprintd.enable;
       sttCleanup = c.workstation.stt.cleanup;
     }'
```

Selected results, all three hosts: `failedAssertions = []`, `borgJobs = []`,
`soundGroupExists = false`, `borgGroupExists = false`, `nixIndex = false`, `nh = false`,
`configurationLimit = null`, `optimise = false`, `fwupd = false`, `fprintd = false`,
`sttCleanup = false`; `warnings` = the four entries listed in P2.

Note for anyone re-running a sweep over *all* of `config.services`: about 20 renamed aliases
(`services.frp`, `services.redis`, `services.man`, `services.opengl`, …) `abort` when forced rather
than throwing, so `builtins.tryEval` cannot catch them. None of them are set in this config; they
have to be excluded by name to get a full listing.
