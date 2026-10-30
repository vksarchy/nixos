# The Potato Wiki

A self-contained manual for **potato**, the light NixOS laptop built from this
repo. Use it to install things, change configs, understand how the machine is
put together, and fix it when it breaks, without help.

> Everything here is specific to potato as of late October 2026
> (nixpkgs `e7439b6`, 2026-10-08; system generation 34). Where potato shares
> a file with `prometheus` or `karuppu`, this wiki says so. Editing a shared
> file changes those machines too.

---

## Contents

1. [Cheat sheet](#1-cheat-sheet): the 20 commands you'll actually use
2. [NixOS in five minutes](#2-nixos-in-five-minutes): the mental model
3. [Meet potato](#3-meet-potato): hardware and why it's set up the way it is
4. [The repo map](#4-the-repo-map): which files matter for potato
5. [Flakes, explained for this repo](#5-flakes-explained-for-this-repo)
6. [How potato is assembled](#6-how-potato-is-assembled): from `flake.nix` to a running system
7. [The override rule](#7-the-override-rule-mkdefault-plain-mkforce): `mkDefault`, plain, `mkForce`
8. [The change workflow](#8-the-change-workflow): edit, build, switch, commit
9. [Recipes](#9-recipes): install a package, add a service, edit a config, and more
10. [What's on potato right now](#10-whats-on-potato-right-now)
11. [Desktop and keyboard cheat sheet](#11-desktop-and-keyboard-cheat-sheet)
12. [Troubleshooting](#12-troubleshooting)
13. [Disaster recovery](#13-disaster-recovery)
14. [Glossary](#14-glossary)
15. [Other docs in this repo](#15-other-docs-in-this-repo)

---

## 1. Cheat sheet

Run everything from the repo: `cd ~/nixos`.

| I want to... | Command |
|---|---|
| Apply my changes (the normal way) | `nre` *(= `nh os switch .#potato`, shows a diff and asks before switching)* |
| Apply my changes (plain NixOS) | `re` *(= `sudo nixos-rebuild switch --flake .#potato`)* |
| Try changes without making them the boot default | `sudo nixos-rebuild test --flake .#potato` |
| Just check it builds | `nixos-rebuild build --flake .#potato` |
| Undo the last switch | `sudo nixos-rebuild switch --rollback` |
| Try a program once, without installing it | `nix shell nixpkgs#cowsay` or `, cowsay` |
| Find a package name | <https://search.nixos.org/packages?channel=unstable> |
| Check a package exists in *my* pinned nixpkgs | `nix eval --raw .#nixosConfigurations.potato.pkgs.<name>.version` |
| Check what an option is set to on potato | `nix eval .#nixosConfigurations.potato.config.<option.path>` |
| Update all software | `nix flake update` then `nre` |
| Format all Nix files (CI checks this) | `nix fmt` |
| Free disk space | `nh clean all --keep 5` |
| See failed services | `failed` *(= `systemctl --failed`)* |
| Read a service's logs | `journalctl -u <service> -b` (system) / `journalctl --user -u <service> -b` (user) |
| List system generations | `nixos-rebuild list-generations` |
| Which machine am I on? | `whereami` |
| Battery health | `battery-health` |

**The golden rule:** never edit files under `/etc` or `~/.config` that are
symlinks into `/nix/store`. Edit the repo, then rebuild.

**The second golden rule:** if you **create a new file** in the repo, run
`git add <file>` before rebuilding. Flakes only see files git knows about.
This is the #1 cause of "but I just made that file!" errors
([§12.2](#122-build-and-evaluation-errors)).

---

## 2. NixOS in five minutes

If you've used Arch, Debian or similar, here's what's different.

### 2.1 The system is a build output, not a pile of changes

On a normal distro you run `pacman -S foo` and the system mutates. On NixOS,
the entire system (packages, services, users, `/etc` files, your dotfiles via
Home Manager) is **described in `.nix` files**. `nixos-rebuild` reads the
description, **builds** a complete new system, then **switches** to it.

The upshot:

- **No `apt install`/`pacman -S`.** You install software by adding it to a
  `.nix` file and rebuilding. (`nix-env -i` exists. Don't use it, because it
  creates hidden state outside the repo.)
- **The repo is the truth.** If it's not in the repo, it isn't really part of
  the system and won't survive a reinstall.
- **Rebuilding is safe and repeatable.** The same repo plus the same
  `flake.lock` gives the same system, every time.

### 2.2 The Nix store

Every package lives in `/nix/store/<hash>-<name>-<version>/`, read-only. The
hash covers all of the package's inputs, so two versions of the same thing
never collide. `/run/current-system` is a symlink to the store path of the
system you're running:

```
/run/current-system -> /nix/store/azjp...-nixos-system-potato-26.11.20261008.e7439b6
```

Your `~/.config/niri/config.kdl` is a symlink into the store too, which is why
you can't edit it directly.

### 2.3 Generations and rollback

Every `switch` creates a numbered **generation** (potato is on #34). The
`systemd-boot` menu lists recent generations, so **if a change breaks the
machine, reboot and pick the previous entry.** That's your safety net, and
it's why NixOS is hard to brick.

Garbage collection (`nix.gc`, weekly, keeps 7 days; see `modules/baseline.nix`)
deletes old generations, so the net only reaches back about a week.

### 2.4 System vs user (Home Manager)

There are two layers of configuration, both applied by the **same**
`nixos-rebuild` command:

| Layer | Configures | Lives in | Examples |
|---|---|---|---|
| **NixOS** (system) | Whole machine, root-owned | `modules/`, `devices/` | packages in `/run/current-system/sw`, services, kernel, users, fonts |
| **Home Manager** (user `sid`) | `~sid` only | `home/` | `~/.config/*` files, zsh, git identity, user services (swayidle) |

Home Manager runs as a NixOS module here, so you never run
`home-manager switch` on its own. Its activation runs as the systemd unit
`home-manager-sid.service`.

---

## 3. Meet potato

| | |
|---|---|
| **Hardware** | 2015 MacBook Pro (MacBookPro12,1), Intel Broadwell dual-core, **8 GB RAM**, Intel Iris graphics |
| **Disk** | `/dev/sda`: `sda1` = `/boot` (1 GB vfat), `sda2` = `/` (102 GB ext4, **~81% full**), plus a swap partition |
| **Wifi** | Broadcom, in-tree `brcmfmac` driver |
| **Battery** | **Dead**: 0.7% of design capacity, 1172 cycles. It effectively runs on the charger. |
| **Camera** | FaceTime HD (PCIe). No in-tree driver, so it doesn't work. |
| **Role** | "Light server with a minimal desktop": niri + Noctalia, Firefox, mpv, a few apps and games, and the Jellyfin server for `~/Videos` |
| **Previous name** | `mactheus` (same hardware, reinstalled as potato) |

### 3.1 Why potato is tuned the way it is

Every unusual setting in `devices/laptop/potato/default.nix` traces back to
one of three facts.

**1. The battery is dead.** Under a load spike, the charger alone can't keep
up, and the machine **cuts power instantly with nothing in the logs.** It once
did this one second into `nixos-rebuild switch`. So:

| Setting | Effect |
|---|---|
| `no_turbo = 1` (via `systemd.tmpfiles.rules`) | Turbo boost off, so lower peak power |
| `nix.settings.max-jobs = 1`, `cores = 2` | Builds run one at a time |
| `max-substitution-jobs = 2` | Only 2 parallel downloads |
| `nix.daemonCPUSchedPolicy = "idle"`, `daemonIOSchedClass = "idle"` | Nix only uses spare CPU and disk |

The trade-off is that rebuilds are slow. That's deliberate.

**2. It has only 8 GB of RAM.**

| Setting | Effect |
|---|---|
| `zramSwap` (zstd, 25% of RAM) | Compressed swap in RAM, used before the disk swap |
| `vm.swappiness = 180`, `vm.page-cluster = 0` | Tuned for zram |
| `profile.full = false` | Drops the heavy module set (VMs, Steam, AI, etc.) |
| Trimmed Home Manager imports | Drops Steam, kitty, emacs and similar user config |
| btop not autostarted | Saves ~150 MB (`home/niri.nix` strips that line for potato) |
| Tailscale forced off | Saves ~43 MB |
| Bluetooth powered off at boot | Switch it on from Noctalia when needed |

**3. It's old Intel hardware.**

| Setting | Effect |
|---|---|
| `services.thermald.enable` | Intel thermal management |
| `hardware.cpu.intel.updateMicrocode` | CPU bug fixes |
| `intel-media-driver` + mpv `hwdec=auto-safe` | Video decodes on the GPU instead of the weak CPU |
| `hardware.enableAllFirmware = lib.mkForce false` | Baseline turns it on; here it would only fetch an unneeded, flaky b43 blob |
| `baseline.webcam = false` | No uvcvideo, since the camera isn't USB |
| `auto-optimise-store = true` | Dedupes the store as it grows (the disk is tight) |

**Also:** closing the lid **always** suspends, even on an external monitor
(`services.logind.settings.Login`), and swayidle locks first.

---

## 4. The repo map

The repo lives at `~/nixos` (GitHub: `vksarchy/nixos`, branch `master`). It
holds all three machines, so not every file affects potato.

```
~/nixos
├── flake.nix                  ★ Entry point: inputs + the `potato` definition
├── flake.lock                 ★ Exact pinned versions of every input
├── devices/laptop/potato/
│   ├── default.nix            ★★ POTATO'S OWN SETTINGS: edit this most
│   └── hardware-configuration.nix   disks/kernel modules (generated; rarely touched)
├── modules/                   Feature modules, shared by all machines
│   ├── profiles/workstation.nix  ★ Imports every module + sets defaults
│   ├── baseline.nix           Boot, network, user, locale, fonts, audio, GC
│   ├── packages.nix           Shared CLI/app package groups
│   ├── niri.nix               Compositor, Noctalia, Stylix theme, ly login
│   ├── stt.nix, clipboard.nix, kanata/, tmux.nix, yazi.nix, nixvim.nix ...
│   └── (gaming, media, browser, books, torrent, ...)
├── home/                      Home Manager (user `sid`)
│   ├── minimal.nix            ★ Potato's HM base (git, mpv, zathura, starship, btop)
│   ├── zsh.nix                Shell + aliases (SHARED with prometheus/karuppu)
│   ├── niri.nix               Links niri/ghostty/fuzzel configs, swayidle (SHARED)
│   ├── image-viewer.nix       feh + default apps (SHARED)
│   └── common.nix, steam.nix, greyline.nix   NOT used by potato
├── config/                    Raw config files that HM symlinks into ~/.config
│   ├── niri/config.laptop.kdl ★ Potato's niri config (SHARED with prometheus)
│   ├── ghostty/, fuzzel/, mpv/, zathura/, noctalia/ ...
├── pkgs/                      Custom package definitions
├── scripts/                   Helper scripts (some linked to ~/.local/bin)
├── secrets/                   agenix-encrypted secrets (potato uses NONE)
└── .github/workflows/ci.yml   CI: evaluates potato on every push + weekly
```

★ = files you'll touch most for potato.

### What potato does **not** use

- `home/common.nix`, `home/steam.nix`, `home/greyline.nix`, `modules/emacs/hm.nix`
  (dropped by `hmImports` in `flake.nix`)
- Every module whose `enable` is false (see [§10](#10-whats-on-potato-right-now)).
  Their files are still *imported*, but importing costs nothing. Only
  `enable = true` adds anything.
- `secrets/`: potato isn't an agenix recipient (see [§12.9](#129-secrets--agenix))

---

## 5. Flakes, explained for this repo

### 5.1 What problem flakes solve

Without flakes, NixOS builds against whatever "channel" the machine happens to
have, so two machines (or the same machine a month apart) can build
*different* systems from the same config. A **flake** fixes that:

1. **`flake.nix`** declares the **inputs** (where the code comes from) and the
   **outputs** (what this repo produces).
2. **`flake.lock`** records the **exact git commit** of every input.
3. Same repo + same lock = bit-for-bit the same system, on any machine, at any
   time.

### 5.2 The inputs potato cares about

From `flake.nix`:

| Input | What it is | Used by potato for |
|---|---|---|
| `nixpkgs-unstable` | **All packages and NixOS modules** (nixos-unstable branch) | Everything |
| `home-manager` | User-level config framework | `home/*.nix` |
| `noctalia` | The Noctalia shell (bar, launcher, lock screen) | Desktop |
| `stylix` | System-wide Tokyo Night theming | GTK/Qt colours |
| `nixvim` | Neovim configured in Nix | `nvim` |
| `agenix` | Secret encryption | The `agenix` CLI only (no secrets on potato) |
| `nixard`, `herdr` | Extra CLI tools from GitHub | Installed via `packages.nix` |
| `ai-usagebar` | CLI for a Noctalia bar plugin | Desktop |
| `hermes-agent`, `llm-agents`, `greyline`, `flatpaks` | Other machines' features | Imported but disabled on potato |

### 5.3 `follows`: why every input says `inputs.nixpkgs.follows`

```nix
stylix = {
  url = "github:danth/stylix";
  inputs.nixpkgs.follows = "nixpkgs-unstable";
};
```

Each flake brings its own nixpkgs pin. Without `follows`, potato would download
and evaluate **one nixpkgs per input** (gigabytes, and duplicate libraries in
the store). `follows` says "use *our* nixpkgs instead," so there's exactly one.
On a 102 GB disk that's 81% full, this matters. When you add a new flake input,
**always add the `follows` line** if it has a `nixpkgs` input.

### 5.4 The outputs

```nix
nixosConfigurations = {
  prometheus = mkWorkstation { ... };
  karuppu    = mkWorkstation { ... };
  potato     = mkWorkstation { ... };   # <- this machine
};
formatter.x86_64-linux = nixfmt;        # what `nix fmt` runs
```

When you run `nixos-rebuild switch --flake .#potato`:
- `.` = "the flake in the current directory"
- `#potato` = "the output `nixosConfigurations.potato`"

That's also why you must be **in `~/nixos`** (or give the path:
`--flake ~/nixos#potato`).

### 5.5 Updating = moving the lock

`flake.lock` never changes on its own. Software only updates when you tell it to:

```bash
cd ~/nixos
nix flake update                     # bump ALL inputs to latest
nix flake update noctalia            # bump just one input
nre                                  # build + switch to the new versions
git add flake.lock && git commit -m "flake: update inputs"
```

Notes:
- **`flake.lock` is shared by all three machines.** Committing an update moves
  prometheus and karuppu too, the next time they pull.
- An update on potato means **lots of downloading and some building, slowly**
  (see [§3.1](#31-why-potato-is-tuned-the-way-it-is)). Keep it **plugged in**.
  Let CI tell you first whether the new lock evaluates
  ([§8.4](#84-ci)).
- If an update breaks something: `git checkout flake.lock` (before committing)
  or `git revert` the lock commit, then rebuild. Or roll back
  ([§12.1](#121-the-universal-fix-roll-back)).
- See where you are: `nix flake metadata`.

### 5.6 "Experimental features"?

`nix-command` and `flakes` are technically still labelled experimental.
`modules/baseline.nix` turns them on:
`nix.settings.experimental-features = [ "nix-command" "flakes" ];`. On a fresh
NixOS install (before this config is applied) you have to pass them by hand:
`--extra-experimental-features 'nix-command flakes'`.

---

## 6. How potato is assembled

Here's the full chain from `flake.nix` to the running machine:

```
flake.nix
 └─ nixosConfigurations.potato = mkWorkstation {
      deviceModule = ./devices/laptop/potato/default.nix;
      hmImports    = [ home/minimal.nix home/zsh.nix home/niri.nix home/image-viewer.nix ];
    }
      │
      ├─ mkWorkstation always adds these NixOS modules:
      │     home-manager, flatpaks, agenix, stylix, hermes-agent
      │     + home-manager.users.sid.imports = hmImports
      │     + passes `inputs` and `hostName` to every module
      │
      └─ devices/laptop/potato/default.nix          ← potato's choices
            ├─ imports ./hardware-configuration.nix  ← disks, kernel modules
            ├─ imports modules/profiles/workstation.nix
            │     ├─ imports EVERY module in modules/ (all off until enabled)
            │     └─ sets DEFAULTS (lib.mkDefault):
            │          common set ON  (baseline, niri, kanata, nixvim, yazi, tmux, stt, ...)
            │          heavy set = profile.full  (gaming, media, browser, torrent, ...)
            └─ sets workstation.* toggles, which beat the defaults
```

### 6.1 The `workstation.*` options

Nearly every feature is a module exposing `workstation.<name>.enable` (and
often sub-toggles). A typical module looks like this:

```nix
# modules/media.nix (simplified)
{ config, lib, pkgs, ... }:
let cfg = config.workstation.media; in
{
  options.workstation.media = {
    enable = lib.mkEnableOption "Media tools";
    mpv = lib.mkEnableOption "MPV" // { default = true; };
    vlc = lib.mkEnableOption "VLC" // { default = true; };
  };
  config = lib.mkIf cfg.enable {          # nothing happens unless enabled
    environment.systemPackages =
      lib.optionals cfg.mpv [ pkgs.mpv ]
      ++ lib.optionals cfg.vlc [ pkgs.vlc ];
  };
}
```

So potato's device file mostly reads as a list of switches:

```nix
workstation.media = { enable = true; mpv = true; vlc = false; ... };
```

**To discover what switches a module has,** open the module and read its
`options.workstation.<name>` block. Each `mkEnableOption` is a switch, and its
`default` says what you get if you don't set it.

### 6.2 `profile.full`

`modules/profiles/workstation.nix` has two dials:

- `workstation.profile.enable = true` turns on the **common set**.
- `workstation.profile.full` controls the **heavy set**: gaming,
  virtualization, comms, media, creative, office, ai, browser, torrent,
  retroshare.

Potato sets `full = false`, then **switches individual heavy modules back on**
(gaming → Lutris only, media → mpv only, browser → Firefox only, books, torrent).

### 6.3 `hostName` inside Home Manager

`mkWorkstation` passes `hostName` (= `"potato"`) into every Home Manager
module. That's how shared files behave per machine:

- `home/zsh.nix`: `re`/`nre` expand to `.#potato`, and `whereami` prints `potato`.
- `home/niri.nix`: potato gets `config.laptop.kdl` **minus** the btop autostart line.

Use the same trick for potato-only tweaks in shared HM files ([§9.7](#97-make-a-change-only-for-potato-in-a-shared-file)).

---

## 7. The override rule: `mkDefault`, plain, `mkForce`

When two files set the same option, NixOS uses **priority**:

| Written as | Priority | Who uses it here |
|---|---|---|
| `lib.mkDefault x` | weak (1000) | The profile: "suggested default" |
| `x` (plain) | normal (100) | Device files and modules |
| `lib.mkForce x` | strong (50) | Overruling a module that sets it plainly |

**In practice:**

- To override something the **profile** set: write it plainly in
  `devices/laptop/potato/default.nix`. Plain beats `mkDefault`.
- To override something **`baseline.nix` sets plainly** (it doesn't use
  `mkDefault`): you need `lib.mkForce`. That's why potato has:
  ```nix
  services.tailscale.enable = lib.mkForce false;
  hardware.bluetooth.powerOnBoot = lib.mkForce false;
  hardware.enableAllFirmware = lib.mkForce false;
  ```
- Two plain definitions of the same non-mergeable option with different values
  give the error **"The option `X' has conflicting definition values"**. Fix it
  with `lib.mkForce` on the one you want to win.
- **Lists merge** instead of conflicting. `environment.systemPackages` set in
  five files becomes one combined list, so adding packages in the device file
  never clobbers the others.

---

## 8. The change workflow

### 8.1 The loop

```bash
cd ~/nixos
git pull                                  # 1. start from the latest (other machines may have pushed)
$EDITOR devices/laptop/potato/default.nix # 2. make the change
git add -A                                # 3. make NEW files visible to the flake
nix fmt                                   # 4. format (CI fails on unformatted .nix)
nre                                       # 5. build, show diff, confirm, switch
#    ...use the machine, check it works...
git commit -m "potato: add foo"           # 6. record it
git push                                  # 7. back it up + run CI
```

Commit message convention in this repo: `potato: ...` for potato-only changes,
`<module>: ...` for shared modules, `docs: ...` for docs.

### 8.2 `nre` vs `re` vs `test` vs `boot`

| Command | Builds | Activates now | Boot default | Use when |
|---|---|---|---|---|
| `nre` (nh) | ✅ | ✅ | ✅ | Normal changes. Shows a package diff first and asks. |
| `re` | ✅ | ✅ | ✅ | Same as `nre`, plain output |
| `sudo nixos-rebuild test --flake .#potato` | ✅ | ✅ | ❌ | Risky changes. A reboot undoes them. |
| `sudo nixos-rebuild boot --flake .#potato` | ✅ | ❌ | ✅ | Kernel/driver/login-manager changes. Takes effect on reboot. |
| `nixos-rebuild build --flake .#potato` | ✅ | ❌ | ❌ | "Does it even build?" Leaves `./result` (gitignored). |

Add `--show-trace` to any of them for a detailed stack when evaluation fails.

### 8.3 Before a big rebuild on potato

- **Plug in the charger and leave it alone.** A power cut mid-switch is the
  main way to hurt this machine ([§12.3](#123-the-machine-shut-off-during-a-rebuild)).
- Close Firefox if the build is big (RAM).
- Expect it to be slow, because builds run one at a time at idle priority.
  Downloads from `cache.nixos.org` are fine. Anything that has to *compile*
  locally (rare, mostly custom packages) takes a while.

### 8.4 CI

`.github/workflows/ci.yml` runs on every push to `master` (except `.md`-only
changes) and every Monday:

- **eval**: evaluates `prometheus`, `karuppu` **and `potato`** against the lock.
  A green tick means `nixos-rebuild` will at least get as far as building.
- **lock hygiene**: checks for duplicate nixpkgs in `flake.lock` (that's what
  `follows` prevents).
- **drift**: checks whether the latest nixos-unstable would break any host,
  *before* you run `nix flake update`.
- **fmt**: `nix fmt -- --check` on every tracked `.nix` file.

Check results with `gh run list` and `gh run view <id> --log-failed`.

---

## 9. Recipes

### 9.1 Install a package

**Step 0: decide which kind of install you need.**

```
Do I just want to try it / use it once?
 ├─ yes → nix shell nixpkgs#<name>      (temporary shell with it on PATH)
 │        , <command>                    (comma: runs it once, no install)
 │        nix run nixpkgs#<name>         (runs its main program)
 └─ no, keep it →
      Only on potato?            → devices/laptop/potato/default.nix   ← usual answer
      On every machine?          → modules/packages.nix (pick a group)
      Part of an existing feature
        with a toggle (vlc, foliate)? → flip the toggle in the potato device file
      A GUI app that needs a service,
        a group, or a firewall port?  → look for `programs.<name>.enable` first (§9.2)
```

**Step 1: find the exact attribute name.**

- Search <https://search.nixos.org/packages?channel=unstable> (potato tracks
  **unstable**). The name you need is the **attribute name**, e.g.
  `onlyoffice-desktopeditors`, not the display name.
- Or from the terminal: `nix search nixpkgs <word>`.
- Confirm it exists in **your pinned** nixpkgs:
  ```bash
  nix eval --raw .#nixosConfigurations.potato.pkgs.openttd.version   # → 15.3
  ```
  If that errors with `attribute 'xyz' missing`, the name is wrong, or the
  package is newer than your lock.

**Step 2: check for a `programs.<name>` module.** Some software needs more
than a binary: setuid wrappers, udev rules, a group, firewall ports. On
search.nixos.org, switch to the **NixOS options** tab and search
`programs.<name>`. If one exists, prefer it:

```nix
programs.firefox.enable = true;   # rather than pkgs.firefox in systemPackages
```

(Steam, gamemode, zsh, niri, tmux and kdeconnect all work like this.)

**Step 3: add it.** For potato only, append to the existing list in
`devices/laptop/potato/default.nix`:

```nix
environment.systemPackages = [
  pkgs.spotify
  pkgs.corsix-th
  ...
  pkgs.openttd
  pkgs.gnome-calculator      # ← new, with a short comment if it's not obvious
];
```

Some attributes are nested: `pkgs.haskellPackages.hledger`,
`pkgs.python3Packages.requests`, `pkgs.nerd-fonts.jetbrains-mono`.

**Step 4: rebuild and commit.** Run `nre`, test the program, then
`git commit -am "potato: add gnome-calculator"`.

**Notes:**

- **Unfree software is allowed** (`nixpkgs.config.allowUnfree = true` in
  baseline). Spotify, for example.
- **Flatpak is off on potato** (`flatpak.enable = false`). Prefer nixpkgs.
  To turn it on, set `workstation.flatpak.enable = true` and list apps in
  `workstation.flatpak.packages` (see `modules/flatpak.nix`).
- **"Insecure package" error:** add the exact name-version string to
  `nixpkgs.config.permittedInsecurePackages` (an example for ventoy is in
  `modules/packages.nix`). Understand why it's flagged first.
- **Python with libraries:** `pkgs.python3.withPackages (ps: [ ps.requests ps.rich ])`.
- **For a project** (a dev toolchain, say), don't install it system-wide. Use a
  per-project `flake.nix`/`shell.nix` plus `direnv` (installed and wired up
  with nix-direnv in `home/zsh.nix`).

**Install for every machine instead:** add it to the right list in
`modules/packages.nix`:

| Group | Toggle | On potato? |
|---|---|---|
| `toolsPackages` | `baseline.packages.tools` | ✅ yes |
| `toolsExtraPackages` | `baseline.packages.toolsExtra` | ❌ no |
| `devPackages` | `baseline.packages.dev` | ❌ no |
| `appsPackages` | `baseline.packages.apps` | ❌ no |

Put it in `toolsPackages` if potato should have it too.

**User-level install (Home Manager)** works as well: `home.packages = [ pkgs.foo ];`
in `home/minimal.nix` (potato-only HM file). It does the same job as
`systemPackages`. This repo puts nearly everything in `systemPackages`, so
stay consistent with that unless the program is tied to its HM config.

### 9.2 Enable a service

Search NixOS options for `services.<name>`. Most services are a one-liner,
plus whatever options they need:

```nix
# devices/laptop/potato/default.nix
services.syncthing = {
  enable = true;
  user = "sid";
  dataDir = "/home/sid";
  openDefaultPorts = true;
};
```

Then run `nre` and check it with `systemctl status syncthing`. Logs:
`journalctl -u syncthing -b`.

If you need a firewall port: `networking.firewall.allowedTCPPorts = [ 8080 ];`
(lists merge, so this doesn't clobber SSH's port 22).

**Think about RAM.** Potato has 8 GB, so check what's using memory with `btop`
(Mod+Shift+B) before adding long-running services.

### 9.3 Turn an existing feature on or off

Most things already have a switch. Look in `modules/<feature>.nix` for its
options, then set them in the potato device file:

```nix
workstation = {
  media.vlc = true;            # bring back VLC
  books.foliate = true;        # add Foliate
  gaming.steam = true;         # Steam (heavy; needs 32-bit libs, already on)
  flatpak.enable = true;       # turn flatpak on
  kanata.enable = false;       # stop the keyboard remapper entirely
};
```

Because the profile only uses `mkDefault`, a plain value here always wins.

### 9.4 Remove a package

Delete its line, then run `nre`. It disappears from `PATH` immediately. The
files stay in the store until garbage collection, so you can still roll back.
**Your app data in `~/.config`/`~/.local/share` isn't touched.** Delete that by
hand if you want it gone.

If the package comes from a **shared** list (`modules/packages.nix`), don't
delete it there (that removes it from the other machines). Either turn off its
group toggle for potato, or ask whether that group should be split, the way
`toolsExtra` was split out of `tools` for potato.

### 9.5 Edit an app's config file (dotfiles)

Configs reach `~/.config` in one of three ways. Find out which before editing:

```bash
ls -l ~/.config/niri/config.kdl
# → /nix/store/...-home-manager-files/.config/niri/config.kdl   = managed by HM
```

| If `~/.config/<app>/<file>` is... | Edit this instead | Applied by |
|---|---|---|
| A symlink into `/nix/store`, from `xdg.configFile."x".source = ../config/...` | The file in `~/nixos/config/...` | `nre` |
| A symlink, from `xdg.configFile."x".text = ''...''` or a `programs.<app>.settings` block | The `.nix` file that defines it (grep for it) | `nre` |
| A real file (not a symlink) | Edit it directly. It's **not** managed (and won't survive a reinstall). | The app itself |

Find who manages a file:

```bash
cd ~/nixos && grep -rn '"zathura/zathurarc"\|zathura' home/ modules/ | head
```

**Where potato's configs come from:**

| Config | Source in repo | Defined in | Shared? |
|---|---|---|---|
| niri | `config/niri/config.laptop.kdl` (+ `noctalia.kdl`) | `home/niri.nix` | ⚠️ with prometheus |
| ghostty | `config/ghostty/tokyo-night.ghostty` | `home/niri.nix` | all niri hosts |
| fuzzel | `config/fuzzel/tokyonight.fuzzel.ini` | `home/niri.nix` | all niri hosts |
| mpv keys | `config/mpv/input.conf` | `home/minimal.nix` | potato's HM file |
| mpv.conf | inline `hwdec=auto-safe` | `home/minimal.nix` | potato's HM file |
| zathura | `config/zathura/zathurarc` | `home/minimal.nix` | potato's HM file |
| btop | `programs.btop.settings` | `home/minimal.nix` | potato's HM file |
| starship | `programs.starship` (default theme) | `home/minimal.nix` | potato's HM file |
| git | `programs.git.settings` | `home/minimal.nix` | potato's HM file |
| zsh | `programs.zsh` | `home/zsh.nix` | ⚠️ all hosts |
| default apps | `xdg.mimeApps` | `home/image-viewer.nix` + `home/minimal.nix` | mixed |
| tmux | `programs.tmux.extraConfig` | `modules/tmux.nix` | all hosts |
| nvim | `programs.nixvim` | `modules/nixvim.nix` | all hosts |
| yazi | `programs.yazi.settings` | `modules/yazi.nix` | all hosts (⚠️ `~/.config/yazi` is ignored) |
| Noctalia bar | **its own settings UI** (Mod+Space) → `~/.config/noctalia/` | not managed on potato | n/a |

**Fast iteration on niri:** niri live-reloads its config, but HM's copy is
read-only. To experiment, temporarily replace the symlink with a real copy:

```bash
cp --remove-destination "$(readlink -f ~/.config/niri/config.kdl)" ~/.config/niri/config.kdl
chmod u+w ~/.config/niri/config.kdl
$EDITOR ~/.config/niri/config.kdl          # niri reloads on save; `niri validate` checks it
# when happy: copy your changes into ~/nixos/config/niri/config.laptop.kdl, then:
rm ~/.config/niri/config.kdl && nre
```

(If you skip the `rm`, HM refuses to overwrite the real file, or moves it to
`config.kdl.backup`. See [§12.4](#124-home-manager-would-be-clobbered).)

### 9.6 Add a keybinding

Edit `config/niri/config.laptop.kdl` inside `binds { ... }`:

```kdl
Alt+G { spawn "gnome-calculator"; }
Alt+Shift+G { spawn-sh "ghostty -e htop"; }     // spawn-sh = run through a shell
```

Check for clashes first. `Mod+Shift+Slash` shows all current binds. Then run
`nre`. ⚠️ This file is **shared with prometheus**. For a potato-only bind, see
the next recipe.

### 9.7 Make a change only for potato in a shared file

Shared Home Manager files get `hostName`. Use it:

```nix
# home/zsh.nix: an alias only potato gets
shellAliases = {
  ls = "eza";
  ...
} // lib.optionalAttrs (hostName == "potato") {
  sync-od = "onedrive --sync";
};
```

Or put potato-only HM settings straight into `home/minimal.nix`, which **only
potato imports**. That's the easier option:

```nix
# home/minimal.nix
programs.zsh.shellAliases.sync-od = "onedrive --sync";   # merges with zsh.nix's set
```

For the niri config, `home/niri.nix` already rewrites `config.laptop.kdl` for
potato with `builtins.replaceStrings`. Follow the same pattern (it includes an
`assert` so a renamed line fails loudly instead of silently). For anything
bigger, it's cleaner to split off a `config/niri/config.potato.kdl` and choose
it by `hostName`.

For **system-level** things, the potato device file *is* the potato-only place.

### 9.8 Add a shell alias or function

- All machines: `home/zsh.nix` → `shellAliases` (or `initContent` for functions).
- Potato only: `home/minimal.nix` → `programs.zsh.shellAliases.<name> = "...";`

After `nre`, open a new terminal (or `exec zsh`).

### 9.9 Add a script to `~/.local/bin`

1. Put it in `scripts/<name>` with a shebang (e.g. `#!/usr/bin/env bash`).
2. Link it from `home/minimal.nix`, the same way `toggle-monitor-tv` is:
   ```nix
   home.file.".local/bin/<name>" = {
     source = ../scripts/<name>;
     executable = true;
   };
   ```
3. Run `git add scripts/<name>`, then `nre`. `~/.local/bin` is on `PATH` for
   niri keybinds too (`environment.localBinInPath`).

If the script needs tools that aren't installed, either add them as packages
or write it with `pkgs.writeShellScriptBin` inside a module and use full store
paths, like `modules/stt.nix` does.

### 9.10 Write a new module

When a feature has several parts (packages + service + config), or you'd want
it on more than one machine:

```nix
# modules/foo.nix
{ config, lib, pkgs, ... }:
let
  cfg = config.workstation.foo;
in
{
  options.workstation.foo.enable = lib.mkEnableOption "Foo";

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ pkgs.foo ];
    services.foo.enable = true;
  };
}
```

Then:
1. Add `../foo.nix` to `imports` in `modules/profiles/workstation.nix`.
2. Optionally set a default in that file's `config` block:
   `foo.enable = lib.mkDefault false;` (or `lib.mkDefault cfg.full` for heavy things).
3. Turn it on for potato: `workstation.foo.enable = true;` in the device file.
4. `git add modules/foo.nix`, `nix fmt`, `nre`.

### 9.11 Use a package from another flake (not in nixpkgs)

1. Add an input to `flake.nix`, **with `follows`**:
   ```nix
   coolthing = {
     url = "github:someone/coolthing";
     inputs.nixpkgs.follows = "nixpkgs-unstable";
   };
   ```
2. Use it in any module (all modules receive `inputs`):
   ```nix
   { inputs, pkgs, ... }:
   {
     environment.systemPackages = [
       inputs.coolthing.packages.${pkgs.stdenv.hostPlatform.system}.default
     ];
   }
   ```
   (The device file currently takes `{ lib, pkgs, ... }`, so add `inputs` to
   that argument list.)
3. Run `nre`. The lock gets the new input added automatically. Commit
   `flake.nix` **and** `flake.lock`.

### 9.12 Package something yourself

See `pkgs/future-cursor.nix` and `pkgs/zennotes/default.nix` for examples.
`pkgs/mov-cli.nix` shows the other common case: taking a package nixpkgs
already has and extending it (extra Python plugins from PyPI, a source patch,
an extra tool on its wrapper's PATH) with `overridePythonAttrs`.
Load it with `pkgs.callPackage ../pkgs/<name>.nix { }` (see the top of
`modules/packages.nix`). Building locally is slow on potato.

For one-off binaries (an AppImage, say), `appimage-run ./thing.AppImage` is
installed. (`distrobox` isn't. It's in the `dev` group, which is off on
potato.)

### 9.13 Change keyboard layout (kanata)

- **On the fly:** press **Alt+K**, pick `colemak` / `qwerty` / `corne` /
  `cheapino` in fuzzel. Or run `pkexec kanata-switch qwerty` in a terminal.
- **Permanently:** set `workstation.kanata.layout = "qwerty";` in the device file.
- **Turn kanata off entirely:** set `workstation.kanata.enable = false;`.
- The layouts live in `modules/kanata/*.kbd`.
- **Emergency:** if the keyboard does nonsense, run
  `sudo systemctl stop kanata-main` (from an SSH session or a TTY) to get the
  raw layout back.

### 9.14 Update just one program to a newer version

Everything comes from the one pinned nixpkgs, so updating "just Firefox" really
means updating the nixpkgs input (`nix flake update nixpkgs-unstable`), which
updates everything. That's normal and expected on NixOS. If you truly need one
newer package without the rest, ask how to add a second nixpkgs input. It's
possible, but it costs disk space.

### 9.15 Sync this repo with other machines

The repo is the same on all three machines. Whoever pushes last wins, so
always `git pull` before editing. If `git pull` reports conflicts in
`flake.lock`, usually the simplest fix is to take theirs
(`git checkout --theirs flake.lock`) and run `nix flake update` again later.

---

## 10. What's on potato right now

### 10.1 Feature switches

| `workstation.*` | Potato | Notes |
|---|---|---|
| `profile.enable` / `profile.full` | ✅ / ❌ | Common set on, heavy set off |
| `baseline` | ✅ | Boot, wifi (NetworkManager), user `sid` (zsh), PipeWire, fonts, Bluetooth, weekly GC |
| `baseline.webcam` | ❌ | Camera has no driver |
| `baseline.packages.tools` | ✅ | Everyday CLI set (see 10.2) |
| `baseline.packages.toolsExtra` / `apps` / `dev` | ❌ / ❌ / ❌ | |
| `niri` | ✅ | niri + Noctalia + Stylix (Tokyo Night) + ly login + nemo + fuzzel |
| `universalClipboard` | ✅ | Alt+C / Alt+V copy/paste everywhere |
| `kanata` | ✅ (default) | Colemak |
| `nixvim`, `yazi`, `tmux` | ✅ (default) | |
| `stt` | ✅ | Whisper `base` model kept warm (`whisper-server` user service), Alt+T |
| `polkit`, `ssh` | ✅ (default) | SSH: key-only, user sid, port 22 open |
| `localsend` | ✅ | LAN file transfer |
| `gaming` | ✅ Lutris only | 32-bit graphics libs on (for Wine) |
| `media` | ✅ mpv only | |
| `browser` | ✅ Firefox only | |
| `books` | ✅ calibre + zathura | |
| `torrent` | ✅ | qBittorrent |
| `jellyfinServer` | ✅ | Streams `~/Videos` to the phone on the home LAN, port 8096 (see [§12.16](#1216-jellyfin-videos-on-the-phone)) |
| `emacs`, `zennotes`, `androidTransfer`, `flatpak`, `hermes` | ❌ | |
| `virtualization`, `comms`, `creative`, `office`, `ai`, `retroshare` | ❌ | Off through `profile.full = false` |
| `backup` (borg) | ❌ | Needs a secret; potato has none |
| `surfshark` | ❌ | Needs a secret |

### 10.2 Packages

**Potato-only** (device file): spotify, corsix-th (Theme Hospital engine;
needs the original game's data files), onlyoffice-desktopeditors, blanket,
cliamp, onedrive (run `onedrive --sync` by hand; there's no background
service), openttd, mov-cli (with the Jellyfin and YouTube plugins, see
[§12.17](#1217-mov-cli-jellyfin-and-youtube-in-the-terminal)), safeeyes (as a
service), intel-media-driver, jellyfin (server, as a service).

**From `tools`** (`modules/packages.nix`): agenix, nixard, herdr, rsync,
lazygit, claude-code, zip/unzip/7zip, fzf, jq, wget, curl, git, gh, htop,
tree, eza, ghostty, fastfetch, starship, lazyssh, nixfmt, whois, parted,
usbutils, smartmontools, pciutils, file, dig, oh-my-zsh, autojump, screen,
speedtest, parallel, ani-cli, yt-dlp, pomodoro, dysk, hledger, cmatrix, bat,
rclone, lsof, psmisc, **comma**, **nh**, direnv, snixembed, appimage-run,
typer, trashy, the future-cyan cursor.

**From the niri module:** noctalia, ai-usagebar, xwayland-satellite, swayimg,
nemo, fuzzel, gpu-screen-recorder, wl-clipboard, mpvpaper, swayidle.

**From other modules:** mpv, firefox, lutris, calibre, zathura, qbittorrent,
localsend, whisper-cpp + stt scripts, neovim (+ripgrep), yazi, tmux, kanata,
feh (HM).

List everything that's actually installed:
```bash
ls /run/current-system/sw/bin | less               # system commands
nix-store -q --requisites /run/current-system | wc -l   # total store paths
```

### 10.3 Services worth knowing

| Service | Kind | What |
|---|---|---|
| `NetworkManager` | system | Wifi. TUI: `nmtui` |
| `pipewire`, `wireplumber` | user | Audio |
| `bluetooth` | system | Off at boot; toggle in Noctalia |
| `thermald` | system | Thermal |
| `power-profiles-daemon`, `upower` | system | Power |
| `kanata-main` | system | Keyboard remapper |
| `sshd` | system | SSH in |
| `display-manager` (ly) | system | Login screen |
| `nix-gc.timer` | system | Weekly garbage collection |
| `whisper-server` | user | STT model kept warm |
| `swayidle` | user | Lock after 3 min / before sleep |
| `polkit-gnome-authentication-agent-1` | user | GUI password prompts |
| `safeeyes` | user | Break reminders |
| `jellyfin` | system | Media server, <http://192.168.1.24:8096> |
| `home-manager-sid` | system (oneshot) | Applies your HM config on switch |

---

## 11. Desktop and keyboard cheat sheet

**Login:** ly (matrix animation) → session `niri`. **Shell:** Noctalia. **Theme:** Tokyo Night.

`Mod` = Super/Cmd key. The layout is **Colemak** (via kanata), so the
"vim-like" keys are **N E I M** (left / right / down / up), not HJKL.

### Apps and system

| Keys | Action |
|---|---|
| `Alt+Ctrl+Return` | Terminal (ghostty) |
| `Alt+Space` | App launcher (fuzzel) |
| `Mod+Space` | Noctalia settings |
| `Alt+L` | Lock screen |
| `Alt+U` | yazi file manager |
| `Mod+N` | Neovim |
| `Alt+B` | Calibre |
| `Mod+Shift+B` | btop |
| `Alt+T` | Speech-to-text: start / stop dictation |
| `Alt+C` / `Alt+V` | Copy / paste in **any** window |
| `Alt+K` | Switch keyboard layout |
| `Ctrl+Alt+Space` | Play/pause media |
| `Mod+Shift+Slash` | **Show all keybindings** |
| `Mod+Shift+E` / `Shift+Alt+Delete` | Log out (quit niri) |
| `Mod+Shift+P` | Monitors off |

### Windows and workspaces

| Keys | Action |
|---|---|
| `Alt+W` | Close window |
| `Alt+N` / `Alt+E` (or arrows) | Focus column left / right |
| `Alt+Ctrl+N` / `Alt+Ctrl+E` | Move column left / right |
| `Alt+M` / `Alt+I` | Workspace up / down |
| `Alt+1..9` | Go to workspace |
| `Alt+Shift+1..9` | Send column to workspace |
| `Alt+O` | Overview |
| `Alt+F` / `Alt+Shift+F` | Maximize column / fullscreen |
| `Mod+R` | Cycle column width (⅓, ½, ⅔) |
| `Mod+Minus` / `Mod+Equal` | Width −/+ 10% |
| `Mod+V` | Toggle floating |
| `Mod+W` | Tabbed column |
| `Alt+[` / `Alt+]` | Pull a window into / push it out of a column |
| `Print`, `Mod+S`, `Alt+Shift+S` | Screenshot (selection) → `~/Pictures/Screenshots` |
| `Mod+Shift+S` / `Shift+Print` | Screenshot window / screen |

### Terminal (tmux, zsh)

- **Every new terminal auto-attaches to tmux** session `ws-<workspace id>`
  (`home/zsh.nix`).
- tmux prefix: **`Alt+S`**. Splits: `prefix \` (side by side), `prefix -`
  (stacked). Panes: `prefix n/e/m/i`. Windows: `prefix y/u`.
  Copy mode: `v` to select, `y` to copy (to the system clipboard).
- fzf: `Ctrl+T` files, `Ctrl+R` history, `Alt+Shift+C` cd.
- Handy aliases: `ls`→eza, `nv`→nvim, `lg`→lazygit, `ya`→yazi,
  `rm`→**trash** (recoverable with `trash restore`), `serv`/`running`/`failed`
  (systemctl views), `yt`/`ytm` (yt-dlp).

---

## 12. Troubleshooting

### 12.1 The universal fix: roll back

If something broke after a switch:

```bash
sudo nixos-rebuild switch --rollback       # back to the previous generation
```

If the desktop won't come up or the machine won't boot: **reboot, and in the
systemd-boot menu** (it appears on boot; hold Space if it doesn't) **choose an
older generation.** Once you're in, either fix the repo and rebuild, or make
that generation permanent:

```bash
nixos-rebuild list-generations
sudo nix-env -p /nix/var/nix/profiles/system --switch-generation <N>
sudo /nix/var/nix/profiles/system/bin/switch-to-configuration boot
```

Rolling back the system **does not** roll back your repo. Afterwards, use
`git log`/`git diff` to find and fix (or `git revert`) the change that broke
things.

### 12.2 Build and evaluation errors

Read the **last** lines of the error first. Add `--show-trace` for the full chain.

| Error says | Meaning | Fix |
|---|---|---|
| `path '/nix/store/...-source/foo.nix' does not exist` / `getting status of ...: No such file` | You created a file but didn't `git add` it | `git add <file>` |
| `warning: Git tree '/home/sid/nixos' is dirty` | Uncommitted changes. **Just a warning.** | Ignore, or commit |
| `undefined variable 'pkgs'` / `'lib'` / `'inputs'` | The file's argument list `{ lib, pkgs, ... }:` is missing it | Add it to the braces at the top |
| `attribute 'foo' missing` (on `pkgs.foo`) | Wrong package name, or removed/renamed in nixpkgs | Check on search.nixos.org (unstable). Removed packages often leave an alias error that names the new one. |
| `The option 'x.y' does not exist` | Typo, or the option moved/was renamed upstream | Search options on search.nixos.org. Rename it. |
| `The option 'x' has conflicting definition values` | Two files set it differently | `lib.mkForce` the one you want ([§7](#7-the-override-rule-mkdefault-plain-mkforce)) |
| `syntax error, unexpected ...` | Missing `;`, `}` or `]`, or an unclosed `''` | Every `name = value` ends with `;`. Lists have **no** commas. `nix fmt` errors also point at the line. |
| `has an unfree license` | Unfree isn't allowed | Shouldn't happen (allowUnfree is on), unless you're using a separate `nixpkgs` import |
| `is marked as insecure` | Known-vulnerable package | `permittedInsecurePackages` ([§9.1](#91-install-a-package)) |
| `is marked as broken` | Doesn't build in this nixpkgs | Wait for a fix, use an alternative, or roll back the lock |
| `evaluation warning: 'x' has been renamed to 'y'` | Upstream rename; still works for now | Rename it to `y` before it becomes an error |
| `hash mismatch in fixed-output derivation` | Upstream file changed (custom package / fetchurl) | Update the `hash`/`sha256` to the "got:" value **only if you trust the source** |
| `error: cannot ... Read-only file system` | Trying to write into `/nix/store` | Edit the repo, not the store/symlink |
| Lots of `building ...` lines, very slow | Something isn't in the binary cache and is compiling | Normal for custom packages. Check `nix.settings.substituters` if *everything* builds. |

Diagnostic tools:

```bash
nix eval .#nixosConfigurations.potato.config.services.thermald.enable    # what is X set to?
nix repl                                                                 # interactive exploration:
#   :lf .
#   nixosConfigurations.potato.config.workstation.media
#   nixosConfigurations.potato.pkgs.firefox.meta.description
nix flake check --no-build      # evaluate everything (all 3 hosts; slow on potato)
```

### 12.3 The machine shut off during a rebuild

This is the dead battery ([§3.1](#31-why-potato-is-tuned-the-way-it-is)).

1. Power on. The bootloader still has the old generation, so it will
   almost certainly boot. If it doesn't, pick an older entry.
2. Check the store for half-written paths:
   ```bash
   sudo nix-store --verify --check-contents --repair
   ```
   (This takes a while. It re-downloads anything corrupt.)
3. Run `nre` again, **plugged in, idle, with nothing heavy open**.
4. If zsh history got corrupted (null bytes, "corrupt history file"), this
   happened before: back up `~/.zsh_history`, then strip the null bytes with
   `tr -d '\000' < ~/.zsh_history.bak > ~/.zsh_history`.

### 12.4 Home Manager "would be clobbered"

```
Existing file '/home/sid/.config/foo/bar' is in the way of '/nix/store/...'
```
or `home-manager-sid.service` failed.

HM refuses to overwrite a **real** file it doesn't own. This repo sets
`backupFileExtension = "backup"`, so usually HM moves the old file to
`bar.backup` and carries on. It fails when **`bar.backup` already exists too**.

```bash
journalctl -u home-manager-sid -b --no-pager | tail -30   # which file?
mv ~/.config/foo/bar.backup ~/.config/foo/bar.backup.old   # or delete it if not needed
nre
```

### 12.5 Disk full

`/` is ~81% full. When a build fails with `No space left on device`:

```bash
df -h /
nh clean all --keep 5            # keep the last 5 generations, delete older ones + GC
# or the raw way:
sudo nix-collect-garbage --delete-older-than 3d
nix-collect-garbage -d           # also your user profile
rm -f ~/nixos/result             # an old `build` output pins its whole closure
du -sh ~/.cache ~/Downloads ~/.local/share/Trash 2>/dev/null
trash empty --all                # `rm` is aliased to trash, so deleted files live in the bin!
dysk                             # nicer df
```

GC can only delete what no generation references. Once you've deleted old
generations, **you can't roll back to them.**

### 12.6 Wifi / network

```bash
nmtui                             # menu to pick a network
nmcli device wifi list
nmcli device wifi connect "SSID" --ask
journalctl -b -u NetworkManager | tail -50
lsmod | grep brcmfmac             # driver loaded?
sudo modprobe -r brcmfmac && sudo modprobe brcmfmac   # reload it
```

Wifi passwords live in `/etc/NetworkManager/system-connections/`. They aren't
in the repo, so back them up before a reinstall.

### 12.7 Sound

```bash
wpctl status                      # sinks/sources, * = default
wpctl set-default <id>
systemctl --user restart pipewire pipewire-pulse wireplumber
```

The volume keys go through Noctalia. If the bar says "no default output",
pick an output in Noctalia's audio panel.

### 12.8 Bluetooth

It's **powered off at boot** on purpose. Turn it on from Noctalia's bluetooth
panel, or run `bluetoothctl power on`. Then
`bluetoothctl scan on` / `pair <MAC>` / `connect <MAC>`.

### 12.9 Secrets / agenix

Potato has **no secrets** and **isn't a recipient** in `secrets/secrets.nix`.
So:

- Never set `age.secrets.*` (or enable `backup`, `surfshark` or `hermes`, which
  need one) on potato. The rebuild will **fail at activation**, because it
  can't decrypt.
- The `ANTHROPIC_API_KEY` / DeepSeek blocks in `home/zsh.nix` silently do
  nothing on potato (the files don't exist). That's expected.
- To give potato secrets: add the output of
  `cat /etc/ssh/ssh_host_ed25519_key.pub` to `secrets/secrets.nix` as a host,
  add it to `allHosts`, run `agenix --rekey` **from a machine that can already
  decrypt** (prometheus), commit, pull on potato, *then* reference
  `age.secrets.*`. Background reading: `secrets-hermes.md`, `REINSTALL.md` §2.

### 12.10 Desktop problems (niri / Noctalia / login)

| Symptom | Try |
|---|---|
| Bar/shell gone | `noctalia &` from a terminal, or log out and back in |
| niri config error after a change | `niri validate -c ~/.config/niri/config.kdl`; niri shows a red error banner and keeps the last good config |
| Black screen after login | `Ctrl+Alt+F2` → TTY → log in → `journalctl --user -b \| grep -i niri` → roll back if needed |
| Login screen broken | Boot an older generation, or from a TTY: `sudo systemctl restart display-manager` |
| A keybind does nothing | Is something else using it? (`Mod+Shift+Slash`.) Is the program installed? (`which <cmd>`.) Is the script on PATH? |
| Screen doesn't lock / locks too soon | `systemctl --user status swayidle`. Timeout is 180 s in `home/niri.nix`. |
| Copy/paste odd in an app | Alt+C/V go through `universal-clip` (`modules/clipboard.nix`). Ctrl+Shift+C/V still work in terminals. |
| Password prompts don't appear (GUI) | `systemctl --user restart polkit-gnome-authentication-agent-1` |
| Video stutters / CPU hot | Check hw decoding: run `mpv --msg-level=vd=v file.mkv` and look for `vaapi`. Check `vainfo` (`nix shell nixpkgs#libva-utils`). |

### 12.11 Speech-to-text (Alt+T)

```bash
systemctl --user status whisper-server
journalctl --user -u whisper-server -b
wpctl status | grep -i -A3 sources       # is a mic present and unmuted?
stt-unmute-mic
```

To save ~120 MB of RAM: set `workstation.stt.keepWarm = false;` (slower
first-press), or `workstation.stt.enable = false;`.

### 12.12 A service failed

```bash
failed                                    # systemctl --failed
systemctl status <unit>
journalctl -u <unit> -b --no-pager | tail -50
journalctl -b -p err                      # all errors this boot
journalctl -b -1 -p err                   # errors in the PREVIOUS boot (e.g. after a crash)
```

### 12.13 Hot, slow, or randomly powering off

- Powering off under load = dead battery. Reduce load. Don't re-enable turbo.
- Check turbo is actually off: `cat /sys/devices/system/cpu/intel_pstate/no_turbo` → `1`.
- Temps: `sensors` (`nix shell nixpkgs#lm_sensors`) or btop.
- `systemctl status thermald`.
- Memory: btop; `zramctl` shows zram usage.

### 12.14 CI is red

```bash
gh run list --limit 5
gh run view <id> --log-failed
```

- **fmt** failed → run `nix fmt`, commit, push.
- **eval potato** failed → the same error you'd see locally:
  `nix eval .#nixosConfigurations.potato.config.system.build.toplevel.drvPath`.
- **drift** failed → nixos-unstable broke something upstream. **Don't
  `nix flake update` yet.** Wait, or fix the config first.

### 12.15 SSH into potato from another machine

```bash
ssh sid@potato      # by IP on the LAN: `ip -4 a` on potato
```

Only the key in `modules/ssh.nix` (`vks@tutamail.com`) can log in. No
passwords, no root. Tailscale is off on potato, so this only works on the
same network. SSH is your lifeline when the desktop is broken.

### 12.16 Jellyfin (videos on the phone)

**How it's wired.** `workstation.jellyfinServer` in the device file turns on
`modules/jellyfin.nix`. Jellyfin can't see into `/home/sid` (it's `0700`), so
`~/Videos` is bind-mounted **read-only** into the service at
`/srv/media/videos`. That path only exists inside the service. On the host
`/srv/media` stays empty, which is normal.

| Library | Type | Folder to enter in the web UI |
|---|---|---|
| Shows | Shows | `/srv/media/videos/Shows` |
| Clips | Home videos and photos | `/srv/media/videos/Clips` |

**Folder layout.** Shows: `Shows/Show Name (Year)/Season 01/...`. Wrong
match → open the show in the web UI, **⋮ → Identify**. Clips: one folder per
channel, videos inside. A Home Videos library opens on those channel folders,
not on a flat list of videos.

**Phone.** Official *Jellyfin* app, same wifi, server
`http://192.168.1.24:8096` (it usually finds potato on its own). Only the
home LAN `192.168.1.0/24` is let through the firewall. Away from home won't
work while Tailscale is off.

**Hardware decoding** is limited to what Broadwell has: H.264, MPEG-2, VC-1,
VP8. Most clips are `.webm` (VP9), which the phone plays directly but potato
transcodes on the CPU, slowly. If playback stutters, set the app's quality
to **Max/Original** so the phone plays the file as it is. Transcoding
settings live in the module (`forceEncodingConfig`), so changes made in the
web UI's Playback page are **reset on every restart**.

**Checks:**

```bash
systemctl status jellyfin
journalctl -u jellyfin -b | grep -E 'ERR|WRN' | grep -v socket
curl -s localhost:8096/System/Info/Public            # "StartupWizardCompleted": true
find ~/Videos -type f -size 0                       # 0-byte files fail to probe ("streams and format are both null")
```

- **New files don't show up** → Dashboard → Libraries → **Scan All
  Libraries** (the realtime monitor usually catches them on its own).
- **Library looks empty but the scan ran** → check what Jellyfin actually
  indexed (the state is root-only):

  ```bash
  sudo sh -c 'nix shell nixpkgs#sqlite -c sqlite3 /var/lib/jellyfin/data/jellyfin.db' <<'SQL'
  select Type, count(*) from BaseItems where Path like '/srv/media/videos/%' group by Type;
  SQL
  ```

  Items listed there → it's the view, not the scan: switch the library to
  the **Folders** view, or pull-to-refresh / log out and in on the phone.
- **"Folder not found" when adding a library** → you typed
  `/home/sid/Videos/...`; use `/srv/media/videos/...`.

### 12.17 mov-cli (Jellyfin and YouTube in the terminal)

```bash
mov-cli <query>               # search Jellyfin (the default scraper)
mov-cli -s youtube <query>    # search YouTube
```

Pick a result in fzf (with chafa thumbnails) and it plays in mpv.

**How it's wired.** mov-cli is only a front end. Every source is a pip
plugin, and the nixpkgs package ships just `mov-cli-test`. `pkgs/mov-cli.nix`
builds `mov-cli-jellyplex` and `mov-cli-youtube` from their PyPI wheels and
adds them to mov-cli's own Python environment, since mov-cli finds plugins
by importing them. Installing them any other way (pip, a separate package)
won't work. The config, `config/mov-cli/config.toml`, is linked read-only by
`home/minimal.nix`: edit the repo copy, not `~/.config/mov-cli/config.toml`
(`mov-cli -e` opens the read-only link). mov-cli always reads
`~/.config/mov-cli`, ignoring `XDG_CONFIG_HOME`.

**Jellyfin login** goes in `~/.config/mov-cli/.env`, which is deliberately
not in the repo:

```env
JELLY_URL = "http://localhost:8096/"
JELLY_USERNAME = "..."
JELLY_PASSWORD = "..."
```

**Problems:**

- **"Could not find a scraper by the id ..."** → the plugin isn't in
  `[mov-cli.plugins]` or isn't in the package. The error lists the scrapers
  that *are* loaded. The `films`/`anime` ones in mov-cli's own hints are
  third-party plugins that aren't installed here.
- **"You haven't set the 'JELLY_URL' env!"** → the `.env` above is missing.
- **YouTube: "Requested format is not available"** → the plugin asked
  yt-dlp for one stream with both video and audio, which YouTube no longer
  serves for most videos. `pkgs/mov-cli.nix` patches that to
  `bestvideo+bestaudio/best`. If it comes back after a plugin update, the
  patch's `--replace-fail` will instead fail the build, pointing at the line
  that changed.
- **YouTube breaks in other ways** → usually yt-dlp is too old for a
  YouTube change. Run `nix flake update nixpkgs` to get a newer one (see
  [§9.14](#914-update-just-one-program-to-a-newer-version)).
- **"An update is available! pip install ..."** → turned off with
  `skip_update_checker`. pip doesn't apply on NixOS. Updates come from
  bumping the versions in `pkgs/mov-cli.nix` or nixpkgs.

---

## 13. Disaster recovery

### 13.1 System won't boot at all (not even old generations)

1. Boot a NixOS USB installer.
2. Mount and enter the installed system:
   ```bash
   sudo mount /dev/sda2 /mnt
   sudo mount /dev/sda1 /mnt/boot
   sudo nixos-enter --root /mnt
   ```
3. From inside, you can fix the config and run
   `nixos-rebuild boot --flake /home/sid/nixos#potato`, or roll back the
   profile as in [§12.1](#121-the-universal-fix-roll-back).

### 13.2 Reinstalling potato from scratch

Because everything is in the repo, a reinstall is short. Potato has **no
secrets**, so no host-key ceremony is needed (unlike prometheus's `REINSTALL.md`).

**Before wiping, back up:** `~` (Documents, Downloads, game data, Calibre
library, `~/.config` for app state such as qBittorrent/OneDrive/Firefox
profiles), `/etc/NetworkManager/system-connections/` (wifi passwords),
`~/.ssh`, `~/.config/gh` (GitHub login). Also back up untracked notes in
`~/nixos` (`git status`, plus `*.local.md`).

**Then:**
1. Boot the NixOS installer, partition (ESP + root + optional swap) and mount
   at `/mnt` (+ `/mnt/boot`).
2. Get the repo:
   ```bash
   nix-shell -p git
   git clone https://github.com/vksarchy/nixos /mnt/home/sid/nixos   # private repo: needs a token
   ```
3. Generate fresh hardware config (the UUIDs change on new partitions):
   ```bash
   nixos-generate-config --root /mnt --show-hardware-config \
     > /mnt/home/sid/nixos/devices/laptop/potato/hardware-configuration.nix
   ```
   Keep the `broadcom-43xx.nix` import (the generator should add it on its own).
4. Install:
   ```bash
   cd /mnt/home/sid/nixos && git add -A
   sudo nixos-install --flake .#potato \
     --option experimental-features 'nix-command flakes'
   ```
   Keep the charger in!
5. Set the password (`nixos-install` asks for root's; then
   `nixos-enter --root /mnt -c 'passwd sid'`), reboot, then
   `sudo chown -R sid:users ~/nixos`.
6. Commit the new `hardware-configuration.nix` (run `nix fmt` first, or CI fails).

`guide.md` walks through the same process for a sibling machine ("tomato").

### 13.3 Things that are NOT in the repo (back them up yourself)

- Everything in `/home/sid` that isn't a config (documents, game data, downloads)
- Noctalia's settings (`~/.config/noctalia/`, not managed on potato)
- Firefox profile, qBittorrent state, OneDrive token (`~/.config/onedrive`)
- Jellyfin's users, libraries and watch history (`/var/lib/jellyfin`, root-only). The
  videos themselves are just `~/Videos`.
- Wifi passwords, SSH keys, gh auth
- Untracked/gitignored notes (`*.local.md`)

There's **no automatic backup** on potato (`backup` is off). `rclone` and
`onedrive` are installed if you want to push important folders somewhere.

---

## 14. Glossary

| Term | Meaning |
|---|---|
| **Attribute / attrset** | Nix's key-value map: `{ a = 1; b = "x"; }`. `pkgs.firefox` is attribute `firefox` of the set `pkgs`. |
| **Closure** | A package plus everything it depends on, recursively |
| **Derivation** | A build recipe. Building it produces a store path. |
| **Evaluation** | Nix reading `.nix` files and working out *what* to build. Most config errors happen here, before any building. |
| **Flake** | A repo with `flake.nix` + `flake.lock`: pinned inputs, named outputs |
| **Generation** | One numbered, bootable version of the system |
| **Home Manager (HM)** | Nix-managed user config (`~/.config`, user services) |
| **Input** | A dependency of the flake (nixpkgs, home-manager, ...) |
| **`lib.mkIf`** | "Only apply this block if the condition is true." What makes `enable` switches work. |
| **`mkDefault` / `mkForce`** | Weak / strong priority ([§7](#7-the-override-rule-mkdefault-plain-mkforce)) |
| **Module** | A `.nix` file that declares `options` and/or sets `config` |
| **nh** | Friendlier front-end for rebuilds/cleanup (`nre`, `nh clean`) |
| **nixpkgs** | The giant repo of all packages and NixOS modules |
| **Option** | A setting like `services.thermald.enable`. Browse them at search.nixos.org/options. |
| **Store / store path** | `/nix/store/<hash>-name`: immutable package directories |
| **Substituter / binary cache** | Where prebuilt packages download from (`cache.nixos.org`), so you don't compile |
| **Unstable** | The nixos-unstable branch: rolling, newest packages. Potato tracks it. |
| **`,` (comma)** | Run any command from nixpkgs once without installing it: `, cowsay hi` |

### Nix syntax in 30 seconds

```nix
{ lib, pkgs, ... }:              # a function: the module's arguments
{
  services.foo.enable = true;    # every assignment ends with ;
  services.foo = {               # same thing, nested
    enable = true;
    port = 8080;
  };
  environment.systemPackages = [ pkgs.a pkgs.b ];   # list: spaces, NO commas
  x = "string ${pkgs.hello}";    # interpolation (gives a store path)
  y = ''
    multi-line string
  '';
  z = if cond then a else b;
  w = lib.optionals cond [ pkgs.c ];   # [ pkgs.c ] if cond, else [ ]
  # comments start with #
}
```

More detail: `syntax.md` in this repo.

---

## 15. Other docs in this repo

| File | Read it for |
|---|---|
| `README.md` | Overview of all hosts and the module map |
| `flake-explained.md` | Deep dive into `flake.nix` |
| `syntax.md` | Nix language syntax |
| `potato-changes.md` | How potato was added to the repo, and why |
| `future-potatoe.md` | How the toggles/profile system works; recipe for another light machine |
| `promvspotat.txt` | What prometheus has that potato doesn't |
| `guide.md` | Setting up "tomato", another potato-class machine |
| `stt-module-explanation.md` | How Alt+T speech-to-text works |
| `ssh-explained.md` | SSH setup |
| `secrets-hermes.md` | agenix secrets workflow |
| `nixos-audit.md` | Audit of the config (findings referenced in potato's comments) |
| `REINSTALL.md` | Prometheus reinstall (a good reference for the backup checklist) |

Outside docs:
- Package/option search: <https://search.nixos.org> (choose **unstable**)
- NixOS manual: <https://nixos.org/manual/nixos/unstable/>
- Home Manager options: <https://home-manager-options.extranix.com/> (choose **unstable/master**)
- niri wiki: <https://github.com/YaLTeR/niri/wiki>
- Nix language basics: <https://nix.dev/tutorials/nix-language>
- Community help: <https://discourse.nixos.org>
