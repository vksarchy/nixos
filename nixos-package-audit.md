# NixOS configuration audit: packages and module structure

**Repo:** `~/nixos`, branch `potato`, working tree as of 2026-11-01. This includes the staged changes and one unstaged line (`pkgs.obsidian` in `devices/laptop/potato/default.nix:83`).
**Method:** I read every module and Home Manager file end to end. Then I ran read-only `nix eval` on all three hosts for `environment.systemPackages` and `home-manager.users.sid.home.packages`, and ran `nix fmt -- --check` on the two new files. Nothing was edited, built or switched.
**Relation to `MODULE-TWEAKS.md`:** that document (staged, 2026-10-31) already covers 28 code-quality findings. This audit covers the *package* side: inventory, grouping and the target layout. Where the two overlap, this report cites its finding numbers (`MT#n`) and does not repeat the argument.

Host shorthand used below: **pro** = prometheus, **kar** = karuppu, **pot** = potato.

---

## A. Repository architecture

```
flake.nix
 └─ mkWorkstation { deviceModule, hmImports ? baseHmImports, extraHmImports, extraModules }
     ├─ devices/<class>/<host>/default.nix          ← one per host
     │    ├─ ./hardware-configuration.nix
     │    └─ modules/profiles/workstation.nix       ← imports ALL 30 feature modules
     │          └─ sets workstation.* = mkDefault …  (gated on workstation.profile.enable,
     │                                                 heavy set gated on profile.full)
     ├─ home-manager.nixosModules.home-manager       (useGlobalPkgs, useUserPackages)
     │    └─ users.sid.imports = hmImports ++ extraHmImports
     ├─ flatpaks / agenix / stylix / hermes-agent NixOS modules
     └─ specialArgs = { inputs }   ;  HM gets inputs + hostName (from osConfig)
```

Key facts:

- **Three hosts.** They are defined at `flake.nix:157-181`. pro and kar take `baseHmImports` (`flake.nix:95-105`). pot overrides `hmImports` completely (`flake.nix:173-180`): it swaps `home/common.nix` for `home/minimal.nix` and drops steam, greyline and emacs.
- **One profile.** `modules/profiles/workstation.nix` imports every feature module (`:13-55`) and turns them on with `lib.mkDefault`. Two switches control it: `profile.enable` and `profile.full` (`:57-65`). Device files override what they need.
- **Option namespace.** Almost everything lives under `workstation.<feature>`. The exceptions are `mount.storagebox` (`modules/storagebox.nix:12`) and the package buckets under `workstation.baseline.packages.*`, which are declared in `modules/packages.nix:131-136` and not in `baseline.nix`.
- **Two module shapes are in use:**
  1. **Category plus per-app bools.** `enable` comes from `mkEnableOption`, and each app has its own `mkEnableOption … // { default = true; }`, collected with `lib.optionals`. Used in ai, books, browser, comms, creative, gaming, media, office, torrent and diagnostics.
  2. **Single switch.** `enable` installs a fixed set or configures a service. Used in localsend, zennotes, androidTransfer, niri, clipboard, kanata, stt, yazi, nixvim, tmux, polkit, ssh and hermes.
- **One cross-layer bridge.** `modules/emacs/system.nix` declares only `workstation.emacs.enable`. `modules/emacs/hm.nix:9` reads it through `osConfig`. No other HM module does this, which is why pot needs its own `hmImports` list.
- **Custom packages** are loaded with `callPackage` and no overlays:
  - `pkgs/future-cursor.nix`, loaded at `modules/packages.nix:10`
  - `pkgs/zennotes/default.nix`, loaded at `modules/zennotes.nix:16`
  - `pkgs/mov-cli.nix`, loaded at `devices/laptop/potato/default.nix:84`
- **Flake-input packages:** agenix, nixard, herdr, noctalia, ai-usagebar, llm-agents (grok), howcopy (vendored at `vendor/howcopy`) and hermes-agent (through its NixOS module).
- **`nixpkgs.config`:** `allowUnfree` is set in `baseline.nix:25`. `allowInsecurePredicate` is set in `diagnostics.nix:17-18` and covers ventoy only.
- **CI** (`.github/workflows/ci.yml`) evaluates the `toplevel.drvPath` of all three hosts and runs `nix fmt -- --check $(git ls-files '*.nix')`, which also checks staged files.
- **Not wired in:**
  - `modules/storagebox.nix` is imported nowhere, so it is dead code.
  - `learnix.nix` is a learning scratchpad, not a module (see H1).

---

## B. Package inventory

Only real package references are listed. NixOS and HM *program or service options* (`programs.steam.enable`, `services.jellyfin.enable`, `programs.git.enable`, …) appear separately in B.3. Package names were checked against the evaluated package lists; every attribute below evaluates.

### B.1 System scope (`environment.systemPackages` unless noted)

#### `modules/packages.nix` (102 entries in four buckets)

Gates are `workstation.baseline.packages.{tools,toolsExtra,dev,apps}`. The profile sets all four to `mkDefault true` (`workstation.nix:72-77`). pot sets `toolsExtra`, `dev` and `apps` to false (`potato/default.nix:146-151`).

**`tools` (pro kar pot), lines 12-64**

| Line | Package | Suggested category | Duplicate of |
|---|---|---|---|
| 12 | `inputs.agenix…default` | cli/nix | |
| 13 | `inputs.nixard…default` | cli/nix | |
| 14 | `inputs.herdr…default` | cli (HM config in `home/herdr.nix`) | |
| 15 | rsync | cli | NixOS default package set (harmless) |
| 16 | lazygit | cli/dev | |
| 17 | claude-code | ai | |
| 18, 22, 21 | zip, unzip, _7zip-zstd | cli | |
| 19 | fzf | cli | (`zsh.nix:95` sources it by store path) |
| 20 | jq | cli | `clipboard.nix:103` |
| 23, 26 | wget, curl | cli | curl also at `stt.nix:315` |
| 24 | git | cli | HM `programs.git` (`common.nix:24`, `minimal.nix:14`) |
| 25 | htop | diagnostics/system | (btop comes from HM) |
| 27, 28, 52, 39 | tree, eza, bat, file | cli | |
| 29 | ghostty | desktop (terminal) | |
| 30 | fastfetch | cli | |
| 31 | starship | shell | HM `programs.starship` (`common.nix:40`, `minimal.nix:58`) |
| 32 | lazyssh | cli | |
| 33 | nixfmt | cli/nix | |
| 34 | whois | diagnostics/network | |
| 35 | parted | diagnostics/storage | |
| 36 | usbutils | diagnostics/hardware | |
| 37 | smartmontools | diagnostics/hardware | **`diagnostics.nix:15`** |
| 38 | pciutils | diagnostics/hardware | |
| 40 | dig (resolves to `bind`) | diagnostics/network | |
| 41 | oh-my-zsh | shell | HM `programs.zsh.oh-my-zsh` (`zsh.nix:164-166`) |
| 42, 44 | screen, parallel | cli | |
| 43 | speedtest | diagnostics/network | |
| 45 | future-cursors (custom) | desktop theme | see H8 |
| 46, 47 | ani-cli, yt-dlp | media/online | yt-dlp is used by the `yt`, `ytm` and `ytv` aliases (`zsh.nix:57-66`) |
| 48 | pomodoro | productivity | |
| 49 | dysk | diagnostics/storage | |
| 50 | hledger | productivity | `ha` alias (`zsh.nix:68`) |
| 51 | cmatrix | toys | |
| 53 | rclone | sync | |
| 55, 56 | lsof, psmisc | diagnostics/system | |
| 57, 58 | comma, nh | cli/nix | nh is needed by the `nre` alias |
| 59 | direnv | shell | HM `programs.direnv` (`zsh.nix:9`) |
| 60 | snixembed | desktop (tray bridge) | |
| 61 | appimage-run | cli | upstream `programs.appimage` exists (MT#19) |
| 62 | typer | toys | |
| 63 | trashy | cli | `rm = "trash"` alias (`zsh.nix:70`) |
| 64 | gh | cli/dev | git credential helper (`common.nix:37`) |

**`toolsExtra` (pro kar), lines 72-77**

| Line | Package | Suggested category | Duplicate of |
|---|---|---|---|
| 72 | spicetify-cli | media | |
| 73 | blueman | desktop | upstream `services.blueman` exists (MT#19) |
| 74 | ffmpeg | media | |
| 75 | llama-cpp | ai | |
| 76 | ocamlPackages.google-drive-ocamlfuse | sync | |
| 77 | youtube-tui | media/online | `potato/default.nix:79` (not active on the same host) |

**`dev` (pro kar), lines 81-88**

| Line | Package | Suggested category | Duplicate of |
|---|---|---|---|
| 81, 84 | rustup, cargo | dev | **both provide `bin/cargo`** (see H3) |
| 82, 83, 85 | nodejs, python3, gcc | dev | python3 also at `stt.nix:316` |
| 86 | rustlings | dev | |
| 87 | terraform | dev | oh-my-zsh `terraform` plugin (`zsh.nix:178`) |
| 88 | distrobox | dev/containers | **no podman or docker is enabled** (H4) |

**`apps` (pro kar), lines 92-126**

| Line | Package | Suggested category | Duplicate of |
|---|---|---|---|
| 92 | safeeyes | desktop | pot uses `services.safeeyes.enable` (`potato:89`) |
| 93 | feh | (drop) | **HM `image-viewer.nix:13`** on every host |
| 94 | drawy | creative | |
| 95 | blanket | media/ambient | `potato:74` |
| 96 | vial | keyboard | **`kanata.nix:116`** |
| 97 | via | keyboard | |
| 98-103 | cbonsai, genact, pay-respects, cool-retro-term, ponysay, cowsay | toys (pay-respects belongs in cli) | |
| 104-106 | systemctl-tui, isd, systemd-manager-tui | diagnostics/system | three TUIs for the same job (H9) |
| 107 | gamescope | gaming | **`karuppu/default.nix:115`** |
| 108 | lynx | tui extras | |
| 109 | opencode | ai | `potato:80` |
| 110 | upiano | toys | |
| 111 | zoom-us | comms | |
| 112 | reddit-tui | tui extras | |
| 113 | figma-linux | creative | |
| 114 | superfile | file management | overlaps with yazi (H9) |
| 115 | speedread | books/reading | |
| 116 | epy | books/reading | |
| 117 | lynis | diagnostics/security | |
| 118 | shell-gpt | ai | |
| 119 | freetube | media/online | |
| 120 | spotify | media | `potato:71` |
| 121 | shellcheck | dev | HM `emacs/hm.nix:85` (pro kar) |
| 122 | cryptomator | sync/security | |
| 123 | inxi | diagnostics/hardware | |
| 124 | wiki-tui | tui extras | |
| 125 | gnome-maps | desktop apps | `potato:78` |
| 126 | cliamp | media | `potato:75` |

#### Feature modules

| File:line | Packages | Condition / hosts | Notes |
|---|---|---|---|
| `diagnostics.nix:14-15` | ventoy, smartmontools | `diagnostics.enable`: **pro pot** (not kar) | ventoy carries `allowInsecurePredicate` (`:17-18`) |
| `niri.nix:35-45` | noctalia (input), ai-usagebar (input), xwayland-satellite, swayimg, nemo, fuzzel, gpu-screen-recorder, wl-clipboard, mpvpaper, swayidle | `niri.enable`: all | swayidle is duplicated by HM `services.swayidle` (`home/niri.nix:55`) |
| `niri.nix:25,29` | base16-schemes, rose-pine-cursor | stylix options, not installs | |
| `clipboard.nix:100-104` | universal-clip (script), wtype, jq | all | wtype and jq are duplicated (stt, packages) |
| `kanata/kanata.nix:112-117` | kanata, kanata-switch, corne-reset, vial | all | `services.udev.packages = [ vial ]` (`:121`) |
| `stt.nix:308-322` | wtype, libnotify, sox, gawk, bc, curl, python3, whisper-cpp, stt-record, stt-unmute-mic | all | the scripts use store paths, so these are PATH leaks (MT#15) |
| `nixvim.nix:17-19` | ripgrep | all | ripgrep is also in HM `emacs/hm.nix:70` |
| `nixvim.nix:255-260` | vimPlugins: flash-nvim, nui-nvim, snacks-nvim, ts-comments-nvim | all | nixvim `extraPlugins`, not systemPackages |
| `tmux.nix:33-38` | tmuxPlugins: vim-tmux-navigator, resurrect, continuum, cpu | `tmux.enable`: **none** (mkDefault false) | |
| `localsend.nix:13` | localsend | all | upstream `programs.localsend` exists (MT#5) |
| `zennotes.nix:16` | zennotes (custom) | pro kar | |
| `android-transfer.nix:23-34` | go-mtpfs, libmtp, android-file-transfer, android-tools | pro kar | |
| `ai.nix:28-36` | grok (llm-agents input), code-cursor, lmstudio (off by default) | pro kar | |
| `books.nix:28-32` | komga (off), calibre, foliate, zathura | pro (all three), pot (calibre and zathura); **kar has none** (books is not in the profile) | |
| `browser.nix:44-45` | firefox, chromium-wrapped (symlinkJoin, `:14-29`) | pro kar both; pot firefox only | |
| `comms.nix:28-32` | discord, telegram-desktop, element-desktop (profile turns it off), kotatogram-desktop (off) | pro kar | |
| `creative.nix:25-28` | gimp, audacity, obs-studio | pro kar | |
| `gaming.nix:56-61` | lutris, mangohud, bottles, vulkan-tools, pokerth | pro kar all; pot lutris, mangohud, vulkan-tools | |
| `media.nix:35-41` | jellyfin-desktop, feishin (profile turns it off), picard, termusic, vlc, mpv | pro kar (minus feishin); pot mpv | |
| `office.nix:25-27` | gnome-calculator, obsidian | pro kar | |
| `torrent.nix:20-22` | qbittorrent | all (pot enables it explicitly) | |
| `surfshark.nix:71` | wireguard-tools | pro | also pulled in by wg-quick (harmless duplicate) |
| `storagebox.nix:55` | cifs-utils | **none** (module not imported) | |
| `virtualization.nix:352-355` | libvirt, qemu-utils | systemd unit `path`, not installed | |
| `polkit.nix:61` | polkit_gnome | referenced by store path only, on purpose | |
| `baseline.nix:98-104` | **fonts.packages**: nerd-fonts.{jetbrains-mono, sauce-code-pro, geist-mono}, inter, alegreya | all | three of these repeat in HM `emacs/hm.nix:80-82` |
| `baseline.nix:141` | xdg-desktop-portal-gtk (extraPortals) | all | |

#### Device files

| File:line | Packages | Notes |
|---|---|---|
| `potato/default.nix:57` | intel-media-driver (`hardware.graphics.extraPackages`) | host-specific; keep |
| `potato/default.nix:70-86` | spotify, corsix-th, onlyoffice-desktopeditors, blanket, cliamp, onedrive, openttd, gnome-maps, youtube-tui, opencode, net-tools, fdupes, obsidian *(unstaged)*, mov-cli (custom), howcopy (input) | 6 of these repeat packages.nix buckets that are off on pot (MT#26) |
| `prometheus/default.nix:54-57` | vulkan-tools, rocmPackages.clr (`graphics.extraPackages`) | vulkan-tools is a CLI, not a driver (H6) |
| `prometheus/default.nix:254` | hplip (`services.printing.drivers`) | keep |
| `prometheus/default.nix:263-266` | nix.doc, system-config-printer | |
| `karuppu/default.nix:25-28` | vulkan-tools, rocmPackages.clr (`graphics.extraPackages`) | identical to pro |
| `karuppu/default.nix:113-118` | nix.doc, gamescope, protonup-qt, goverlay | gamescope duplicates `apps` |

#### Flatpak (strings, not Nix attributes)

These are in `workstation.nix:102-106`: `app.zen_browser.zen`, `com.github.tchx84.Flatseal` and `org.onlyoffice.desktopeditors`. They apply to pro and kar; pot has flatpak off and installs OnlyOffice from nixpkgs instead. `yazi.nix:80-90` switches its opener on `config.workstation.flatpak.enable` to match.

### B.2 Home Manager scope (`home.packages`)

| File:line | Packages | Hosts |
|---|---|---|
| `home/image-viewer.nix:13` | feh | all |
| `modules/emacs/hm.nix:68-89` | emacsWrapped (`:31`), ripgrep, fd, git, libvterm, cmake, gnumake, glib.dev, libtool, symbola, nerd-fonts.symbols-only, nerd-fonts.sauce-code-pro, nerd-fonts.geist-mono, alegreya, languagetool, aspellWithDicts [en], shellcheck, sqlite, graphviz, nil | pro kar (`emacs.enable`, off on pot) |
| `modules/emacs/hm.nix:54-65` | doomSyncPath (git, cc, pkg-config, cmake, …) | activation PATH only, not installed |

### B.3 Program and service modules (not package declarations)

These install packages *implicitly*. Do not move them into package lists.

- **NixOS:**
  - `programs.niri`, `programs.steam` (`gaming.nix:45`), `programs.gamemode` (`:51`), `programs.virt-manager` (`virtualization.nix:317`), `programs.yazi`, `programs.tmux`, `programs.nixvim`, `programs.zsh`, `programs.dconf`, `programs.fuse.userAllowOther`
  - `services.{tailscale, pcscd, pipewire, upower, power-profiles-daemon, udisks2, gvfs, displayManager.ly, openssh, syncthing, jellyfin, hermes-agent, flatpak, borgbackup, ollama (pro), printing, avahi, thermald (pot), safeeyes (pot)}`
  - `virtualisation.libvirtd`, `hardware.bluetooth`, `hardware.keyboard.qmk` (pro)
- **Home Manager:**
  - `programs.{home-manager, git, starship, btop, kitty, direnv (+nix-direnv), zoxide, zsh (+oh-my-zsh), ssh}`
  - `services.{swayidle, emacs, greyline (disabled)}`
  - stylix targets

### B.4 Dynamic or helper-built references (reported separately)

| Reference | Where | Why it can't be pinned down statically |
|---|---|---|
| `inputs.<x>.packages.${system}.default` (agenix, nixard, herdr, noctalia, ai-usagebar, howcopy), `inputs.llm-agents…grok` | packages.nix:12-14, niri.nix:35-37, potato:85, ai.nix:29 | version and contents come from `flake.lock` |
| hermes CLI | `services.hermes-agent.addToSystemPackages = cfg.addToCli` (`hermes.nix:81`) | the upstream module decides what gets installed (pro only) |
| `chromium-wrapped` | browser.nix:14-29 | symlinkJoin that rewraps two binaries |
| `emacsWrapped` | emacs/hm.nix:19-45 | `emacs-pgtk.pkgs.withPackages` plus a wrapper |
| `whisperCpp`, the `writeShellScriptBin` outputs (universal-clip, stt-record, stt-unmute-mic, kanata-switch, corne-reset) | stt.nix, clipboard.nix, kanata.nix | local derivations |
| `aspellWithDicts (d: [ en ])` | emacs/hm.nix:84 | helper function |
| `future-cursors`, `zennotes`, `mov-cli` | `pkgs/` | local `callPackage`; mov-cli bundles PyPI plugin wheels |
| `config.programs.niri.package` | clipboard.nix:35 | resolved from the niri module |

---

## C. Package categorization (what you actually have)

These groups come from the packages in B, not from a generic template. Every group has at least four real members except where a group already exists as its own module.

| Group | Members (current location) | Becomes |
|---|---|---|
| **CLI core** | rsync, zip, unzip, _7zip-zstd, wget, curl, git, jq, fzf, tree, eza, bat, file, screen, parallel, trashy, fastfetch, lazygit, lazyssh, gh, pay-respects, appimage-run, herdr | `cli.nix` (new; replaces `baseline.packages.tools`) |
| **Nix tooling** | agenix, nixard, comma, nh, nixfmt | sub-flag `cli.nix` (or stay in cli; five items) |
| **Diagnostics: hardware** | usbutils, pciutils, inxi, smartmontools | `diagnostics.hardware` |
| **Diagnostics: storage** | parted, dysk, fdupes (pot), ventoy | `diagnostics.storage` (+ `ventoy` flag) |
| **Diagnostics: network** | dig/bind, whois, speedtest, net-tools (pot) | `diagnostics.network` |
| **Diagnostics: system** | htop, lsof, psmisc, systemctl-tui, isd, systemd-manager-tui, lynis | `diagnostics.system` |
| **Development** | rustup, cargo, rustlings, nodejs, python3, gcc, terraform, distrobox, shellcheck | `dev.nix` (new) |
| **AI** | claude-code, opencode, shell-gpt, llama-cpp, grok, code-cursor, lmstudio | `ai.nix` (existing, extended) |
| **Media: players and music** | mpv, vlc, termusic, jellyfin-desktop, feishin, picard, spotify, spicetify-cli, cliamp, blanket, ffmpeg | `media.nix` (existing, extended) |
| **Media: online video** | yt-dlp, ani-cli, youtube-tui, freetube, mov-cli | sub-flag `media.online` |
| **Gaming** | steam (program), lutris, bottles, mangohud, gamemode, vulkan-tools, pokerth, gamescope, protonup-qt, goverlay, corsix-th, openttd | `gaming.nix` (existing, extended) |
| **Comms** | discord, telegram, element, kotatogram, zoom-us | `comms.nix` (+zoom) |
| **Creative** | gimp, audacity, obs-studio, figma-linux, drawy | `creative.nix` (+figma, drawy) |
| **Office and notes** | obsidian, gnome-calculator, onlyoffice, hledger, pomodoro, zennotes | `office.nix` (+onlyoffice, hledger, pomodoro); zennotes stays separate (custom pkg) |
| **Books and reading** | calibre, foliate, zathura, komga, epy, speedread | `books.nix` (+epy, speedread) |
| **Sync and cloud** | rclone, onedrive, google-drive-ocamlfuse, cryptomator, (syncthing in `retroshare.nix`), (storagebox) | `sync.nix` (new) |
| **Keyboard** | kanata, vial, via (+ qmk on pro) | `kanata.nix` already owns vial; add via |
| **Desktop session** | niri set, ghostty, snixembed, blueman, safeeyes, gnome-maps, future-cursors, nemo | `niri.nix` / a `desktop` sub-flag |
| **Toys and TUI extras** | cmatrix, cbonsai, genact, ponysay, cowsay, cool-retro-term, typer, upiano, lynx, reddit-tui, wiki-tui, superfile | `extras.nix` (new) with `toys` and `tui` flags |
| **Fonts** | baseline fonts + emacs fonts | stay in `baseline.nix`; drop the HM duplicates |

**Groups not worth creating:**
- *Security* would hold only lynis and cryptomator, and each fits better elsewhere.
- *Browsers* already exists as `browser.nix`.
- *Power* settings are all host-specific tunables, not packages.

---

## D. Duplication report

These were verified against the evaluated package lists of each host, not just by searching the text.

### D.1 Same package declared twice in `systemPackages`

| Package | Declarations | Hosts where both are active | Safe to dedupe? |
|---|---|---|---|
| smartmontools | packages.nix:37, diagnostics.nix:15 | pro, pot | Yes, but kar has no `diagnostics.enable` and would **lose** smartctl. Enable diagnostics in the profile first. |
| vial | packages.nix:96, kanata.nix:116 | pro, kar | Yes: kanata owns it (udev rules too) |
| gamescope | packages.nix:107, karuppu:115 | kar | Yes, if gamescope moves into gaming |
| jq | packages.nix:20, clipboard.nix:103 | all | Yes, but see MT#15: clipboard uses a store path; the PATH copy is for you |
| wtype | clipboard.nix:102, stt.nix:310 | all | Yes (same note) |
| curl | packages.nix:26, stt.nix:315 | all | Yes |
| python3 | packages.nix:83, stt.nix:316 | pro, kar | **Careful:** on pot, stt.nix is the *only* source of `python3`, and the `py` alias (`zsh.nix:69`) depends on it (H2) |
| wireguard-tools | surfshark.nix:71, wg-quick module | pro | Harmless; can drop the explicit one |
| rsync, gawk | packages.nix / stt.nix vs NixOS defaults | all | Harmless |

### D.2 Installed at both system and HM level

| Package | System | HM | Hosts |
|---|---|---|---|
| git | packages.nix:24 | common.nix:24 / minimal.nix:14 (`programs.git`), emacs/hm.nix:72 | all |
| starship | packages.nix:31 | `programs.starship` | all |
| direnv | packages.nix:59 | `programs.direnv` (zsh.nix:9) | all |
| oh-my-zsh | packages.nix:41 | `programs.zsh.oh-my-zsh` (zsh.nix:164) | all |
| swayidle | niri.nix:45 | `services.swayidle` (home/niri.nix:55) | all |
| feh | packages.nix:93 | image-viewer.nix:13 | pro, kar |
| ripgrep | nixvim.nix:18 | emacs/hm.nix:70 | pro, kar |
| shellcheck | packages.nix:121 | emacs/hm.nix:85 | pro, kar |
| sauce-code-pro, geist-mono, alegreya | baseline.nix:100-103 (`fonts.packages`) | emacs/hm.nix:80-82 | pro, kar |

### D.3 Configuration duplicated (not packages)

| What | Where | Ref |
|---|---|---|
| `hardware.graphics.enable32Bit` | gaming.nix:53-54, prometheus:51-53, karuppu:22-24 | MT#21 |
| AMD graphics block (vulkan-tools + rocm clr) | prometheus:51-58 ≡ karuppu:22-29 | new |
| zram + `vm.swappiness/page-cluster` | all three device files | MT#18 |
| logind lid policy | potato:94-98, prometheus:241-249 (they differ on purpose in one value) | MT#17 |
| `nix.doc` | prometheus:264, karuppu:114 | new: profile candidate |
| udisks2 / gvfs | niri.nix:49-50, android-transfer.nix:18 | harmless (bool merge) |
| `input` group | baseline.nix:71, kanata.nix:217 | MT#11 |
| HM identity, git, starship, btop, mpv, zathura, calibre script | common.nix ↔ minimal.nix (**the calibre key script has drifted**) | MT#25 |
| `home.username/homeDirectory/stateVersion`, `programs.home-manager` | steam.nix:9-12 repeats common.nix:7-23 | new |
| `EDITOR`/`VISUAL` | nixvim.nix:20-23 (system), common.nix:16-17 (HM) | new |
| Device restates a profile default | potato:154-159 (niri, clipboard, stt, localsend = true), potato:143 (`smartmontools = true` is already the default), potato:168, 196 | MT#13 |

### D.4 Not duplicates, even though they look like it

- **The potato device list vs the `apps`/`toolsExtra` buckets.** spotify, blanket, cliamp, gnome-maps, youtube-tui and opencode are declared twice, but the buckets are **off** on pot, so each host installs them once. This is a *structural* duplicate: the same intent lives in two places. It is not a runtime one.
- **obsidian.** `office.nix:27` and `potato:83` have the same story: office is off on pot.
- **OnlyOffice.** pro and kar get the flatpak; pot gets the nixpkgs build. The two are mutually exclusive by design.

---

## E. Proposed module architecture

The `workstation.*` namespace and the flat `modules/` layout already work. Recommendation: **keep the namespace and keep the profile pattern. Dissolve `packages.nix` into functional modules. Leave the directory regrouping for last, and make it optional.** Moving 30 files is pure churn in `git blame`, and the option names already supply the grouping.

Target, showing **new**, *changed* and moved files:

```text
modules/
├── profiles/workstation.nix      # changed: imports + mkDefault only; gains diagnostics/cli/dev/extras/sync
├── core/                         # (optional move, step 14)
│   ├── baseline.nix              # unchanged scope: boot, nix, locale, user, audio, bt, fonts
│   ├── cli.nix                   # NEW  ← packages.nix tools (minus HM-owned + moved items)
│   ├── polkit.nix  ssh.nix
│   └── memory.nix                # NEW  ← zram/swapfile/sysctl from 3 device files (MT#18)
├── desktop/
│   ├── niri.nix                  # changed: + snixembed, ghostty, nemo already; - swayidle
│   ├── clipboard.nix  kanata/    # kanata: + via
├── diagnostics.nix               # changed: hardware / storage / network / system sub-flags
├── dev.nix                       # NEW  ← packages.nix dev (+ shellcheck)
├── extras.nix                    # NEW  ← toys + tui (from apps)
├── sync.nix                      # NEW  ← rclone, onedrive, gdrive-fuse, cryptomator (+ syncthing later)
├── apps/  ai.nix books.nix browser.nix comms.nix creative.nix gaming.nix media.nix office.nix torrent.nix
│          # changed: each absorbs its packages from packages.nix apps/toolsExtra
├── services/ jellyfin.nix hermes.nix backup.nix retroshare.nix surfshark.nix localsend.nix
│             android-transfer.nix stt.nix flatpak.nix virtualization.nix storagebox.nix zennotes.nix
├── editors/  nixvim.nix emacs/ tmux.nix yazi.nix
└── packages.nix                  # DELETED at the end (after mkRenamedOptionModule aliases, step 12)

home/
├── base.nix          # NEW  ← shared part of common.nix + minimal.nix (identity, git, starship, btop,
│                     #        mpv/zathura config, calibre keys, videos-tidy, toggle-monitor-tv)
├── desktop.nix       # ← rest of common.nix (kitty, webapps, woburn scripts), each gated on osConfig
├── ssh.nix zsh.nix niri.nix image-viewer.nix herdr.nix greyline.nix
└── steam.nix         # changed: gated on osConfig.workstation.gaming.steam; identity lines removed
```

### Each module in detail

| Module | Responsibility | Packages | NixOS options it owns | Flags | Consolidates | Level |
|---|---|---|---|---|---|---|
| `cli.nix` | everyday terminal set on every host | rsync zip unzip _7zip-zstd wget curl git jq fzf tree eza bat file screen parallel trashy fastfetch lazygit lazyssh gh pay-respects herdr + nix tools (agenix nixard comma nh nixfmt) | `programs.appimage` (replaces appimage-run; MT#19) | `enable` only | packages.nix:12-64 | system |
| `diagnostics.nix` | inspect hardware, disks, network, services | see C | `nixpkgs.config.allowInsecurePredicate` (ventoy) | `enable`, `hardware`, `storage`, `network`, `system`, `ventoy` | diagnostics.nix, packages.nix:25,34-40,43,49,55-56, :104-106,117,123; potato:81-82 | system |
| `dev.nix` | language toolchains, infra | rustup (drop `cargo`, H3), rustlings, nodejs, python3, gcc, terraform, shellcheck, distrobox (if a backend is added) | `virtualisation.podman` *if* you keep distrobox | `enable` + `extraPackages` | packages.nix:81-88,121 | system |
| `ai.nix` | AI agents and local LLMs | + claude-code, opencode, shell-gpt, llama-cpp | — | `enable`, **`agents`** (new, the CLI agents), `grok`, `code-cursor`, `lmstudio`, `localLLM` (llama-cpp) | ai.nix, packages.nix:17,75,109,118, potato:80 | system |
| `media.nix` | players, music, online video | + spotify, spicetify-cli, cliamp, blanket, ffmpeg, yt-dlp, ani-cli, youtube-tui, freetube, mov-cli | — | existing per-app flags + `spotify`, `online` (yt-dlp, ani-cli, youtube-tui, freetube), `movCli` | media.nix, packages.nix:46-47,72,74,77,95,119-120,126, potato:71,74-75,79,84 | system |
| `gaming.nix` | games and launchers | + gamescope (→ `programs.gamescope`), protonup-qt, goverlay | `programs.steam`, `programs.gamemode`, graphics 32-bit | existing flags + `extraPackages` (potato's corsix-th and openttd) | gaming.nix, packages.nix:107, karuppu:115-117 | system |
| `comms.nix` | chat and calls | + zoom-us | — | + `zoom` | packages.nix:111 | system |
| `creative.nix` | design and A/V production | + figma-linux, drawy | — | + `figma`, `drawy` (or fold into `enable`) | packages.nix:94,113 | system |
| `office.nix` | docs, notes, finance | + onlyoffice-desktopeditors (when flatpak is off), hledger, pomodoro | — | + `onlyoffice` (default `!config.workstation.flatpak.enable`), `finance` | office.nix, packages.nix:48,50, potato:73,83 | system |
| `books.nix` | reading | + epy, speedread | — | + `tui` | packages.nix:115-116 | system |
| `sync.nix` | cloud and file sync | rclone, onedrive, google-drive-ocamlfuse, cryptomator | later: syncthing (absorb retroshare.nix), storagebox mount | `enable`, `onedrive`, `gdrive`, `cryptomator` | packages.nix:53,76,122, potato:76 | system |
| `extras.nix` | fun and TUI browsing | cmatrix cbonsai genact ponysay cowsay cool-retro-term typer upiano / lynx reddit-tui wiki-tui superfile | — | `toys`, `tui` | packages.nix:51,62,98-103,108,110,112,114,124 | system |
| `kanata.nix` | keyboards | + via | udev, uinput, sudo rules | (unchanged) | packages.nix:96-97 | system |
| `niri.nix` | session | + snixembed, ghostty, blueman (→ `services.blueman`), safeeyes (→ `services.safeeyes`), gnome-maps, future-cursors?; − swayidle | — | + `desktopApps` (maps etc.) | packages.nix:29,45,60,73,92,125 | system |
| `memory.nix` | swap tiers | — | `zramSwap`, `swapDevices`, `boot.kernel.sysctl` | `zramPercent`, `swapfileSize` (null = none), `gamingWatermarks` | 3 device files | system |
| `home/base.nix` | per-user config every host needs | (feh stays in image-viewer) | — | none | common.nix + minimal.nix | **HM** |
| `home/desktop.nix` | heavy per-user bits | kitty | — | read from `osConfig` | common.nix | **HM** |

### Category switch or per-app switches?

The deciding question is **whether any host actually sets a per-app flag**. Here is the evidence from all device files plus the profile:

| Category | Per-app flags set by a host/profile | Recommendation |
|---|---|---|
| gaming | pot sets 6 of 9 | **keep per-app** |
| media | pot sets all 6; the profile sets 2 | **keep per-app** |
| browser | pot: chromium | keep per-app (only 2) |
| books | pot: foliate, zathura | keep per-app |
| diagnostics | pot restates a default | **add sub-groups** (hardware/storage/network/system) rather than one flag per tool: 20+ tools, chosen by group |
| comms | the profile sets element | keep, small |
| ai, creative, office, torrent | **never** | category `enable` plus *new* flags only where a host will diverge (ai.agents for pot). Do not add per-app flags just for symmetry. |
| cli, dev, extras, sync | n/a (new) | `enable` + optional sub-groups; add `extraPackages` (`listOf package`, default `[]`) instead of per-tool bools |

Rule of thumb from this repo: **per-app bools for GUI apps that a light host wants a subset of, sub-group bools for large tool sets, and `extraPackages` for host-unique additions.** The last one keeps host additions *inside* the category instead of in a loose device `systemPackages` list.

Sketch of the two shapes that cover everything, written in your existing style:

```nix
# Sub-group style (diagnostics, extras, sync)
options.workstation.diagnostics = {
  enable   = lib.mkEnableOption "hardware, storage and network diagnostic tools";
  hardware = lib.mkEnableOption "hardware inventory (usbutils, pciutils, inxi, smartctl)" // { default = true; };
  storage  = lib.mkEnableOption "disk tools (parted, dysk, fdupes)" // { default = true; };
  network  = lib.mkEnableOption "network lookups (dig, whois, speedtest, net-tools)" // { default = true; };
  system   = lib.mkEnableOption "process and unit inspection (htop, lsof, psmisc, isd, lynis)" // { default = true; };
  ventoy   = lib.mkEnableOption "Ventoy USB boot creator (insecure, allow-listed)";   # opt-in
};
config = lib.mkIf cfg.enable (lib.mkMerge [
  { environment.systemPackages =
      lib.optionals cfg.hardware [ pkgs.usbutils pkgs.pciutils pkgs.inxi pkgs.smartmontools ]
      ++ lib.optionals cfg.storage [ pkgs.parted pkgs.dysk pkgs.fdupes ]
      ++ lib.optionals cfg.network [ pkgs.dig pkgs.whois pkgs.speedtest pkgs.net-tools ]
      ++ lib.optionals cfg.system  [ pkgs.htop pkgs.lsof pkgs.psmisc pkgs.isd pkgs.lynis ]; }
  (lib.mkIf cfg.ventoy {
    environment.systemPackages = [ pkgs.ventoy ];
    nixpkgs.config.allowInsecurePredicate = pkg: lib.getName pkg == "ventoy";
  })
]);
```

`mkMerge` + `mkIf` is used here because the ventoy branch sets *two different options*. That is where it beats `optionals`. Use `optionals` when only the list changes.

```nix
# Single switch + extraPackages (dev, cli)
options.workstation.dev = {
  enable = lib.mkEnableOption "language toolchains and infra CLIs";
  extraPackages = lib.mkOption { type = lib.types.listOf lib.types.package; default = [ ]; };
};
config = lib.mkIf cfg.enable {
  environment.systemPackages = devPackages ++ cfg.extraPackages;
};
```

**Optional, later: a table-driven helper** (`lib/mk-app-group.nix`). Seven modules (ai, books, comms, creative, media, office, torrent) are the same ~30 lines. A helper that takes `{ name = { pkg; default ? true; desc; }; }` and returns options plus config would cut that to about 8 lines each (MT#27; `learnix.nix` "P4 toys" is the same idea). Do this **after** the moves, and only if you find the repetition annoying. It costs some readability for anyone new to Nix.

---

## F. Migration mapping

| Existing file | Existing declaration | Proposed module | Action |
|---|---|---|---|
| packages.nix:12-14 | agenix, nixard, herdr | cli.nix | move |
| packages.nix:15-16,18-24,26-30,32-33,39,42,44,52,57-58,63-64 | core CLI set | cli.nix | move |
| packages.nix:31,41,59 | starship, oh-my-zsh, direnv | — | **remove** (HM owns them); confirm root does not need them (H5) |
| packages.nix:17 | claude-code | ai.nix (`agents`) | move; **enable `ai.agents` on pot** or pot loses it |
| packages.nix:25,55,56 | htop, lsof, psmisc | diagnostics.system | move; **diagnostics on for every host** first |
| packages.nix:34,40,43 | whois, dig, speedtest | diagnostics.network | move |
| packages.nix:35,49 | parted, dysk | diagnostics.storage | move |
| packages.nix:36,38,123 | usbutils, pciutils, inxi | diagnostics.hardware | move |
| packages.nix:37 | smartmontools | — | **remove** (diagnostics already has it) |
| packages.nix:45 | future-cursors | niri.nix or remove | **decide** (H8) |
| packages.nix:46,47 | ani-cli, yt-dlp | media.online | move; **pot must enable media.online** (aliases) |
| packages.nix:48,50 | pomodoro, hledger | office.nix | move; **pot loses them unless office is enabled there** (they come from `tools` today) |
| packages.nix:51,62 | cmatrix, typer | extras.toys | move; same pot caveat |
| packages.nix:53 | rclone | sync.nix | move; same pot caveat |
| packages.nix:60 | snixembed | niri.nix | move |
| packages.nix:61 | appimage-run | cli.nix → `programs.appimage.enable` | replace (behavior: adds binfmt; MT#19) |
| packages.nix:72,74,77 | spicetify-cli, ffmpeg, youtube-tui | media.nix | move |
| packages.nix:73 | blueman | niri.nix → `services.blueman.enable` | replace (MT#19); keep off on pot |
| packages.nix:75 | llama-cpp | ai.nix (`localLLM`) | move |
| packages.nix:76 | google-drive-ocamlfuse | sync.nix | move |
| packages.nix:81-88 | dev set | dev.nix | move; drop `cargo` (H3); decide on distrobox (H4) |
| packages.nix:92 | safeeyes | niri.nix → `services.safeeyes` | replace; pot already uses the service |
| packages.nix:93 | feh | — | **remove** (HM image-viewer) |
| packages.nix:94,113 | drawy, figma-linux | creative.nix | move |
| packages.nix:95,120,126 | blanket, spotify, cliamp | media.nix | move; pot flips flags instead of listing them |
| packages.nix:96 | vial | — | **remove** (kanata.nix) |
| packages.nix:97 | via | kanata.nix | move |
| packages.nix:98-103,110 | toys | extras.toys | move (pay-respects → cli) |
| packages.nix:104-106,117 | systemctl-tui, isd, systemd-manager-tui, lynis | diagnostics.system | move; consider keeping one TUI (H9) |
| packages.nix:107 | gamescope | gaming.nix → `programs.gamescope` | replace |
| packages.nix:108,112,114,124 | lynx, reddit-tui, superfile, wiki-tui | extras.tui | move |
| packages.nix:109,118 | opencode, shell-gpt | ai.agents | move |
| packages.nix:111 | zoom-us | comms.nix | move |
| packages.nix:115,116 | speedread, epy | books.nix | move |
| packages.nix:119 | freetube | media.online | move |
| packages.nix:121 | shellcheck | dev.nix | move |
| packages.nix:122 | cryptomator | sync.nix | move |
| packages.nix:125 | gnome-maps | niri.nix (`desktopApps`) | move |
| packages.nix:131-136 | `workstation.baseline.packages.*` options | `lib.mkRenamedOptionModule` aliases → cli/dev/… | rename with alias, then delete the file |
| clipboard.nix:102-103 | wtype, jq | — | remove PATH copies (MT#15; both are already in cli) |
| stt.nix:310-316 | wtype libnotify sox gawk bc curl python3 | — | remove PATH copies **after** `py` has another source on pot (H2) |
| niri.nix:45 | swayidle | — | remove (HM service) |
| nixvim.nix:18 | ripgrep | cli.nix | move (it's general-purpose; nvim pickers use it) |
| emacs/hm.nix:80-82 | sauce-code-pro, geist-mono, alegreya | — | remove (system `fonts.packages`); keep symbols-only and symbola |
| emacs/hm.nix:72,85 | git, shellcheck | — | remove (system) |
| potato:71,74,75,79 | spotify, blanket, cliamp, youtube-tui | media flags on pot | replace with options |
| potato:73 | onlyoffice-desktopeditors | office.onlyoffice | replace |
| potato:76 | onedrive | sync.onedrive | replace |
| potato:78 | gnome-maps | niri `desktopApps` | replace |
| potato:80 | opencode | ai.agents | replace |
| potato:81,82 | net-tools, fdupes | diagnostics | replace |
| potato:83 | obsidian *(unstaged)* | office.obsidian | replace (office.enable + calculator=false on pot) |
| potato:72,77 | corsix-th, openttd | `gaming.extraPackages` on pot | move into option (stays in the device file) |
| potato:84 | mov-cli | media.movCli | move |
| potato:85 | howcopy | — | **keep in device** (pot-only, tied to its secret at :18-22) |
| karuppu:114, prometheus:264 | nix.doc | profile | move to profile (`mkDefault`) |
| karuppu:115-117 | gamescope, protonup-qt, goverlay | gaming.nix flags | move; kar keeps them on |
| prometheus:265 | system-config-printer | **keep** (pro printing block) | — |
| prometheus/karuppu graphics | amd block | `workstation.gpu = "amd"` or leave | optional (MT-adjacent) |
| zram/swap/sysctl × 3 | — | memory.nix | MT#18 |
| home/common.nix + minimal.nix | shared block | home/base.nix | merge; resolve the calibre drift |
| home/common.nix:136-151 | phone scripts | home/desktop.nix gated on `osConfig.workstation.androidTransfer.enable` | gate |
| home/common.nix:153-158 | virt-manager dconf | gated on `osConfig.workstation.virtualization.enable` | gate |
| home/steam.nix | whole file | gate on `osConfig.workstation.gaming.steam` | gate + drop :9-12 |
| flake.nix:173-180 | pot `hmImports` override | — | **remove** once all HM modules are gated |
| modules/storagebox.nix | unimported | sync.nix or delete | decide |
| modules/retroshare.nix | Syncthing (misnamed) | `sync.syncthing` | rename (later) |

---

## G. Recommended feature flags

```nix
workstation = {
  profile = { enable; full; };                       # unchanged

  cli         = { enable; extraPackages; };          # new, all hosts
  dev         = { enable; extraPackages; };          # new, full only
  diagnostics = { enable; hardware; storage; network; system; ventoy; };   # profile: enable = mkDefault true
  extras      = { enable; toys; tui; };              # new, full only

  ai       = { enable; agents; grok; code-cursor; lmstudio; localLLM; };
  media    = { enable; jellyfin; feishin; picard; termusic; vlc; mpv; spotify; online; movCli; };
  gaming   = { enable; steam; remotePlay; dedicatedServer; lutris; gamemode; mangohud;
               bottles; vulkan; pokerth; gamescope; protonup; extraPackages; };
  office   = { enable; obsidian; calculator; onlyoffice; finance; };
  comms    = { enable; discord; element; telegram; kotatogram; zoom; };
  creative = { enable; gimp; audacity; obs; figma; drawy; };
  books    = { enable; komga; calibre; foliate; zathura; tui; };
  sync     = { enable; onedrive; gdrive; cryptomator; };      # later: syncthing
  memory   = { zramPercent; swapfileSize; gamingWatermarks; };
  # existing single-switch modules unchanged
};
```

Per-category decision:

- **Per-app switches kept:** gaming, media, browser, books. A real host (pot) picks subsets of these today.
- **Sub-group switches:** diagnostics and extras. The tools are chosen by kind, not one by one.
- **New per-app flags only where a host diverges:** `ai.agents` (pot wants the CLI agents but not Cursor or Grok), `media.spotify` and `media.online` (pot), `office.onlyoffice` (flatpak-off hosts), `sync.onedrive` (pot).
- **No per-app flags:** cli and dev. Nothing varies per tool across hosts; `extraPackages` covers host additions.
- **Defaults:** keep the module defaults *true* for the common case. The profile should not contradict module defaults (MT#13), so move `comms.element = false` and `media.feishin = false` into the module defaults.

---

## H. Problems and risks

### CI blockers (exist today, independent of the refactor)

**H1. Both staged new files fail CI's `nix fmt -- --check $(git ls-files '*.nix')`.**
- `learnix.nix` is **not valid Nix**: nixfmt fails at `learnix.nix:39:9`, "unexpected ','".
- `modules/diagnostics.nix` is reported as "not formatted": aligned `=`, `//` with no space, trailing blank lines.

**Fix:** rename `learnix.nix` to `.md` or keep it untracked, and run `nix fmt modules/diagnostics.nix` before committing.

### Hidden dependencies that a package move would break

**H2. `python3` on potato.**

pot has `dev = false`, so its only `python3` comes from `stt.nix:316`. The `py` alias (`zsh.nix:69`) relies on it.

If you remove the stt PATH leak (MT#15), `py` breaks on pot. The calibre activation script is not affected, because it uses a store path.

`bc`, `sox` and `libnotify` are also on PATH only because of stt.

**H3. `rustup` and `cargo` both provide `bin/cargo`.**

`environment.systemPackages` is a `buildEnv` that ignores collisions, so one of them wins silently, depending on order. Moving packages between modules changes that order, so the winner can flip.

I did not build the closure, so I **cannot tell which one wins today**. Recommendation: drop `cargo` and let rustup manage the toolchain (`rustup default stable`).

**H4. `distrobox` (packages.nix:88) has no container backend.**

The only `virtualisation.podman` reference in the repo is inside `learnix.nix:300`, which is not a module. Either add `virtualisation.podman.enable` in `dev.nix` or drop distrobox.

I can't tell from the repo whether you use it.

**H5. Removing system-level `starship`, `direnv` and `oh-my-zsh`** is safe for user `sid`, because HM installs them and `zsh.nix:160` uses a store path. Root shells and other users would lose them.

Keep `git` at system level: root-run flake operations and `nh` benefit from it.

**H6. `vulkan-tools` in `hardware.graphics.extraPackages`** (prometheus:55, karuppu:26).

That list is for driver and ICD packages. `vulkan-tools` is a CLI (vulkaninfo), and `gaming.vulkan` already installs it. It's harmless, but it is in the wrong place. Leave it alone until you factor out a GPU module.

### Things to decide before moving

**H7. Ventoy on karuppu.**

If the profile turns `diagnostics.enable` on (needed so kar keeps smartctl), kar would also gain ventoy and its insecure exemption.

That is why the sketch in G makes `ventoy` **opt-in** (default false). pro and pot would then need `diagnostics.ventoy = true` to keep it.

**H8. `future-cursors` (packages.nix:45) looks unused.**
- stylix sets the cursor to `BreezeX-RosePine-Linux` (checked with eval).
- Nothing in `config/niri`, `config/noctalia` or `home/` references "Future".
- `config/icons/future-cyan/` is a *hyprcursor* theme, which is a different format.

I can't rule out that you select it by hand in a GUI. Confirm before removing it.

**H9. Overlapping tools (your call; not redundant in the Nix sense):**
- systemctl-tui, isd and systemd-manager-tui do the same job.
- superfile overlaps with yazi.
- swayimg overlaps with feh.
- htop overlaps with btop.

**H10. Dropping per-package installs in favor of upstream `programs.*`/`services.*`** changes behavior: blueman adds a tray applet, appimage adds binfmt, safeeyes autostarts. These are MT#19. Do them as separate commits.

### Do not move

**H11. Host-specific settings stay in the device files:**
- **potato:** RAPL and no-turbo tmpfiles (`:37-41`), the nix throttling (`:42-53`), `intel-media-driver`, `enableAllFirmware`/tailscale `mkForce` (`:121-129`), the logind policy (ExternalPower = ignore, recent commit bd914b8), the jellyfin codec table, and howcopy together with its secret.
- **prometheus:** the rtw89 and PSR fixes, the micmute service, printing/avahi, surfshark, the hermes config, the Windows VM and ollama.
- **karuppu:** the qwerty first-boot layout, hermes off with its reasoning, no surfshark.

**H12. `nixpkgs.config.allowInsecurePredicate` is a single function, not a mergeable list.**

A second module that sets it would collide, so keep exactly one owner (diagnostics). If a second insecure package ever appears, switch to `permittedInsecurePackages`, which merges.

**H13. HM gating needs care.**

`osConfig` is only available because HM runs as a NixOS module (it is). Gating `home/steam.nix` on `osConfig.workstation.gaming.steam` is equivalent to today's setup, because pot has `gaming.steam = false`. However, kar and pro must evaluate the same.

Diff `home.packages` per host before and after (I).

**H14. Profile-level changes affect all three hosts.**

kar is in the CI matrix but outside `MODULE-TWEAKS.md`'s scope, so evaluate it explicitly every step.

**H15. `modules/storagebox.nix` is imported nowhere**, and its `host` option has no default. Importing it as-is is harmless (enable defaults false), but enabling it requires `host` and a credentials file.

### Could not be determined from the repo alone

- Which `cargo` wins today (H3).
- Whether distrobox (H4) or future-cursors (H8) is used.
- Which calibre key mapping is the intended one: `common.nix:184-187` maps up/down to n/e, while `minimal.nix:98-101` maps pagedown/pageup to e/n plus space.
- Flake-input packages (B.4) are opaque beyond their lock.

---

## I. Implementation roadmap

Each step is one commit and changes behavior in at most one deliberate way. Before step 1, capture a baseline. After every step, diff against it. These are the same read-only evals this audit used:

```sh
for h in potato prometheus karuppu; do
  nix eval --json ".#nixosConfigurations.$h.config.environment.systemPackages" \
    --apply 'map (p: p.pname or p.name)' | jq -r '.[]' | sort > /tmp/$h.sys.before
  nix eval --json ".#nixosConfigurations.$h.config.home-manager.users.sid.home.packages" \
    --apply 'map (p: p.pname or p.name)' | jq -r '.[]' | sort > /tmp/$h.hm.before
done
# after a step: same with .after, then  diff /tmp/$h.sys.{before,after}
```

A **pure move** step must show an empty diff, apart from duplicate counts. Anything else is a behavior change and should be named in the commit.

| # | Step | Behavior change? |
|---|---|---|
| 0 | Fix CI: `nix fmt modules/diagnostics.nix`; untrack or rename `learnix.nix` (H1) | no |
| 1 | Profile: `diagnostics.enable = mkDefault true`; make `ventoy` opt-in and set it on pro and pot | kar gains `smartmontools` from diagnostics (it already has it from tools), so no diff |
| 2 | Remove exact duplicates: packages.nix:37 smartmontools, :93 feh, :96 vial; karuppu:115 gamescope | no (diff should be empty) |
| 3 | Remove system starship / oh-my-zsh / direnv (packages.nix:31,41,59), swayidle (niri.nix:45) and the emacs-HM font and git duplicates | root loses three shell tools (H5) |
| 4 | Extend `diagnostics.nix` with sub-groups; move the hardware, storage, network and system tools; move potato:81-82 into it | no |
| 5 | Create `extras.nix` (toys, tui); move from `apps` | no |
| 6 | Fold `apps`/`toolsExtra` items into existing category modules (comms, creative, media, books, ai, gaming, kanata, niri), adding the flags from G | no on pro/kar |
| 7 | Rewrite potato's `systemPackages` as flags (media.spotify, media.online, ai.agents, office.*, sync.onedrive, gaming.extraPackages) | **check pot diff carefully**: claude-code, yt-dlp, ani-cli, hledger, pomodoro, rclone and cmatrix must still be present |
| 8 | Create `dev.nix`; drop `cargo` (H3); decide on distrobox (H4) | yes, if cargo or distrobox goes |
| 9 | Create `sync.nix` | no |
| 10 | Create `cli.nix` from what remains of `tools` (+ ripgrep from nixvim) | no |
| 11 | Remove the stt and clipboard PATH leaks, *after* giving pot a `python3` source if you want `py` there (H2) | yes (MT#15) |
| 12 | Replace the `workstation.baseline.packages.*` options with `lib.mkRenamedOptionModule` aliases, then delete `packages.nix` | no |
| 13 | HM: `home/base.nix` + `home/desktop.nix`, gate on `osConfig`, gate `steam.nix`; delete the pot `hmImports` override in `flake.nix` | yes, if you pick one calibre mapping |
| 14 | `memory.nix`, lid-policy option, `nix.doc` in the profile (MT#17/18) | no |
| 15 | *Optional:* move files into `core/ desktop/ apps/ services/ editors/` | no |
| 16 | *Optional:* table-driven helper for the app-group modules (MT#27) | no |
| 17 | Separately, one commit each: `programs.appimage`, `services.blueman`, `services.safeeyes`, `programs.gamescope`, `programs.localsend` (MT#5, #19) | yes |

Steps 0-2 can go in today. Steps 4-12 are the actual dissolution of `packages.nix`.

---

## J. Final architectural recommendation

The end state is: **one NixOS option per decision, made once, read everywhere.** Package lists live only inside category modules. The profile only says which categories a workstation gets. Device files contain only things that are true of that hardware or that host's role. Home Manager modules read the NixOS options through `osConfig`, so every host can share one HM import list.

The profile ends up as a list of switches:

```nix
config = lib.mkIf cfg.enable {
  workstation = {
    cli.enable         = lib.mkDefault true;
    diagnostics.enable = lib.mkDefault true;
    niri.enable        = lib.mkDefault true;
    # … single-switch modules as today …
    dev.enable         = lib.mkDefault cfg.full;
    extras.enable      = lib.mkDefault cfg.full;
    sync.enable        = lib.mkDefault cfg.full;
    gaming.enable      = lib.mkDefault cfg.full;
    # … rest of the full set …
  };
  environment.systemPackages = [ pkgs.nix.doc ];
};
```

`potato/default.nix` loses its 16-line package list and the restated defaults, so the `workstation` block shows only how pot differs:

```nix
workstation = {
  profile = { enable = true; full = false; };
  baseline.webcam = false;
  diagnostics.ventoy = true;
  ai     = { enable = true; agents = true; grok = false; code-cursor = false; };
  media  = { enable = true; mpv = true; spotify = true; online = true; movCli = true;
             jellyfin = false; picard = false; termusic = false; vlc = false; };
  office = { enable = true; calculator = false; onlyoffice = true; finance = true; };
  sync   = { enable = true; onedrive = true; gdrive = false; cryptomator = false; };
  gaming = { enable = true; steam = false; bottles = false; pokerth = false;
             extraPackages = [ pkgs.corsix-th pkgs.openttd ]; };
  browser = { enable = true; chromium = false; };
  books   = { enable = true; foliate = false; };
  torrent.enable = true;
  emacs.enable = false; zennotes.enable = false; androidTransfer.enable = false;
  flatpak.enable = false; hermes.enable = false;
  jellyfinServer = { … unchanged … };
};
environment.systemPackages = [ inputs.howcopy.packages.${pkgs.stdenv.hostPlatform.system}.default ];
# + the hardware/power block, unchanged
```

`flake.nix` loses the `hmImports` override, so all three hosts become identical three-line entries. Adding a fourth host then means writing a hardware file and the list of things that make it different. It never means copying a package list.
