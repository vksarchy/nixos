# My NixOS configurations

Personal flake-based NixOS + Home Manager setup. Workstations only — modular, hostname-scoped builds, Niri + Noctalia by default.

> **Use with caution.** Review files before applying. Hostnames, usernames, mounts, secrets, and hardware paths are specific to my machines. Modules exist so you can turn pieces off or fork more easily.

## Table of contents

- [Repo structure](#repo-structure)
- [Hosts](#hosts)
- [Important notes](#important-notes)
- [Build commands](#build-commands)
- [Cloning / adapting](#cloning--adapting)
- [Sponsor NixOS](#sponsor-nixos)

## Repo structure

| Path | Purpose |
|------|---------|
| `/config` | App configs (ghostty, niri, noctalia, fuzzel, starship, etc.). Mostly wired through Home Manager into `~/.config`. |
| `/devices` | Per-machine entry points, grouped by form factor (`/laptop`, `/desktop`). Imports modules, sets host options, holds `hardware-configuration.nix`. **Replace hardware configs if you fork this.** |
| `/home` | Home Manager: baseline (`common.nix`), shell (`zsh.nix`), WM (`niri.nix`), extras (`steam.nix`). |
| `/modules` | Feature modules (`baseline`, `niri`, `gaming`, `backup`, …) plus `profiles/workstation.nix` which pulls the common set together. |
| `/pkgs` | Local package definitions. |
| `/scripts` | Small helper scripts. |
| `/secrets` | agenix secrets (encrypted). |
| `/dotfiles` | Extra dotfiles (e.g. Doom Emacs) not always fully Nix-managed. |

## Hosts

Flake outputs are **hostname-only** (no `hostname-profile` combos like `tomato-hypr`):

| Flake attr | Device | Notes |
|------------|--------|--------|
| `tomato` | Laptop | Daily driver. Jellyfin server, Windows guest, Hermes (own agenix secret) |
| `karuppu` | Desktop | Gaming box, AMD GPU. Full profile, no secrets yet — see [INSTALL-KARUPPU.md](INSTALL-KARUPPU.md) |

Build shape:

```text
.#tomato
.#karuppu
```

`prometheus`, `potato` and the old `mactheus` are retired (see git history).
Each host is assembled via `mkWorkstation` in
`flake.nix` (device module + Home Manager imports + optional extras), so
adding a machine is an entry in `nixosConfigurations` plus a directory under
`/devices`. `workstation.profile.full = false` trims the desktop-class NixOS
modules for a lighter machine; pass `hmImports` to `mkWorkstation` to replace
`baseHmImports` as well.

Installing a new machine from this repo: `karuppu`'s
`hardware-configuration.nix` is keyed off partition **labels** (`BOOT`, `nixos`)
rather than UUIDs, so the flake evaluates — and CI checks the host — before the
disk it will live on has been formatted. Worth copying for the next machine.

## Important notes

- **Channel / kernel / unfree:** workstations track **nixpkgs unstable**, **latest kernel**, and **allow unfree**. Automatic GC keeps generations **≤ 7 days**.
- **Baseline:** `/modules/baseline.nix` — boot, networking, users, locale, core services. Enable with `workstation.baseline.enable = true` (on by default via the workstation profile).
- **Packages:** `/modules/packages.nix` — shared packages under `workstation.baseline.packages` with toggles for `tools`, `dev`, and `apps`.
- **Profile:** `/modules/profiles/workstation.nix` imports the common module set. Toggle heavy extras with `workstation.profile.full`.
- **Shell:** **zsh** by default (`home/zsh.nix` in `baseHmImports` in `flake.nix`).
- **Desktop:** **Niri** + **Noctalia Shell** + **Stylix** (Tokyo Night). Display manager is **ly**, default session `niri`.
  - Skip Noctalia: drop the `noctalia` input in `flake.nix`, remove its package from `modules/niri.nix`, and clean startup/spawn lines in `/config/niri`.
- **User:** `sid` — change usernames, home paths, and HM `users.*` if you reuse this.
- **Secrets:** [agenix](https://github.com/ryantm/agenix). You need matching age keys; encrypted files in `/secrets` will not work as-is on another machine. Recipients are listed in `secrets/secrets.nix` — a new host must be added there and `agenix --rekey` run before it can reference any `age.secrets.*`.
- **Kanata:** keyboard remapping module with layout files under `/modules/kanata`.
- Older experiments (multi-profile flake attrs, large server tree, wallpaper blobs) are not part of this tree. Repo is small on purpose.

## Build commands

From the repo root:

```bash
# Laptop (daily driver)
sudo nixos-rebuild switch --flake .#tomato

# Desktop (gaming)
sudo nixos-rebuild switch --flake .#karuppu

# Activate now but do not touch the bootloader (safest when testing)
sudo nixos-rebuild test --flake .#tomato

# Next-boot only
sudo nixos-rebuild boot --flake .#tomato
```

`home/zsh.nix` also defines `re` (`nixos-rebuild switch` for the current host)
and `nre` (`nh os switch`), both resolved from `networking.hostName`, so the
same alias does the right thing on either machine.

Dry-run / build without activating:

```bash
nixos-rebuild build --flake .#tomato
nix build .#nixosConfigurations.tomato.config.system.build.toplevel
```

## Cloning / adapting

1. Clone the repo and enter it.
2. Replace `devices/<type>/<host>/hardware-configuration.nix` with your own (`nixos-generate-config`).
3. Rename host attrs in `flake.nix` and `networking.hostName` in the device module.
4. Change `users.users.sid` / Home Manager `users.sid` if needed.
5. Disable modules you do not want via the device file (`workstation.<module>.enable = false` or `profile.full = false`).
6. Set up agenix (or strip secret references) before rebuild.
7. Rebuild with `sudo nixos-rebuild switch --flake .#<your-host>`.

Most knobs live under the `workstation` option namespace so device files stay short.

## Module map (high level)

| Area | Modules |
|------|---------|
| Core | `baseline`, `packages`, `polkit`, `ssh`, `backup` |
| Desktop | `niri`, `kanata` |
| Editors / tools | `nixvim`, `emacs`, `yazi`, `tmux`, `zennotes`, `stt` |
| Apps | `browser`, `comms`, `media`, `office`, `creative`, `books`, `localsend` |
| Heavy | `gaming`, `virtualization`, `torrent`, `ai`, `hermes`, `surfshark`, `flatpak` |

Enable/disable from the device `default.nix` rather than editing every module.

## Sponsor NixOS

If this ecosystem is useful to you, consider sponsoring NixOS:  
https://github.com/sponsors/NixOS
