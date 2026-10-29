# What changed on potato (not yet pushed)

A review of everything in `~/nix3` on potato that differs from GitHub, so you
can understand it before pushing.

- **Last commit, the same on GitHub and locally:** `52e31e4`, "README: describe
  the single-host tree" (2026-10-14).
- **Branch:** `master`. It's level with `origin/master`. Nothing has been
  committed since then, so every change below is uncommitted work.
- **Running system:** potato is currently running exactly what this working
  tree builds (`/run/current-system` = `./result` =
  `nixos-system-potato-26.11.20261008.e7439b6`). Pushing these changes records
  what's already live; it doesn't change the machine.

---

## At a glance

| File | State | What it is |
|---|---|---|
| `flake.nix` | modified | Adds the `potato` host, plus a new `hmImports` option for `mkWorkstation` |
| `devices/laptop/potato/default.nix` | **new** | Potato's machine settings |
| `devices/laptop/potato/hardware-configuration.nix` | **new** | Potato's disks and kernel modules (generated on potato) |
| `home/minimal.nix` | **new** | A small Home Manager base for light machines |
| `home/niri.nix` | modified | Potato uses the laptop niri config |
| `.github/workflows/ci.yml` | modified | CI also checks potato |
| `README.md` | modified | Documents potato |
| `guide.md` | **new, untracked** | How to set up `tomato` (another potato) |
| `guide-beast.md` | **new, untracked** | How to set up a full gaming machine |
| `potato-changes.md` | **new, untracked** | This file |

Total for tracked files: 7 files, +188 / −18 lines.

---

## 1. `flake.nix`: the core change

### a) `mkWorkstation` gets an `hmImports` argument

```diff
       mkWorkstation =
         {
           deviceModule,
-          extraHmImports ? [ ], # Machine/role specific HM modules
+          hmImports ? baseHmImports, # Override the whole HM import set (e.g. for a non-desktop host)
+          extraHmImports ? [ ], # Machine/role specific HM modules, added on top of hmImports
           extraModules ? [ ],
         }:
 ...
-                  imports = baseHmImports ++ extraHmImports;
+                  imports = hmImports ++ extraHmImports;
```

**What:** a host can now **replace** the Home Manager module list. Before this,
it could only **add** to it.

**Why:** `baseHmImports` always pulls in `common.nix`, `steam.nix`,
`greyline.nix` and the emacs HM module. Turning off `gaming` or `emacs` on the
NixOS side doesn't remove those Home Manager modules. They'd still install
Steam's gamescope autostart, kitty, wireplumber tweaks and so on. Replacing the
list is the only way to keep a light host's user environment light.

**Effect on prometheus:** none. The default is `baseHmImports`, so prometheus
evaluates exactly as it did before.

### b) The `potato` host itself

```nix
potato = mkWorkstation {
  deviceModule = ./devices/laptop/potato/default.nix;
  hmImports = [
    ./home/minimal.nix
    ./home/zsh.nix
    ./home/niri.nix
  ];
};
```

**What:** potato gets a minimal Home Manager set: a small base, your zsh setup,
and niri + noctalia. It doesn't get steam, greyline or emacs.

The comment above `nixosConfigurations` was also reworded. It used to say
"Only prometheus now".

---

## 2. `devices/laptop/potato/default.nix` (new)

Everything that makes potato *potato*, grouped by purpose:

### Hardware care

| Setting | Why |
|---|---|
| `services.thermald.enable = true` | Intel Broadwell (MacBookPro12,1). Prevents thermal throttling surprises. `nixos-audit.md` flagged this hardware as missing it. |
| `hardware.cpu.intel.updateMicrocode = true` | CPU bug and security fixes. |
| `hardware.enableAllFirmware = lib.mkForce false` | Overrides `baseline.nix`. The wifi uses the in-tree `brcmfmac` driver, so the only extra "all firmware" brings in is a legacy b43 blob that won't reliably download. |

### Dead-battery protection

The battery is at 0.7% of its design capacity (1172 cycles). Under load, the
charger alone can't keep up, and the machine cuts power silently. It once did
this a second into a `nixos-rebuild switch`.

| Setting | Why |
|---|---|
| `no_turbo = 1` (via `systemd.tmpfiles`) | No turbo boost, so lower power spikes. |
| `nix.settings.max-jobs = 1`, `cores = 2`, `max-substitution-jobs = 2` | Builds and downloads run one at a time instead of all cores at once. |
| `nix.daemonCPUSchedPolicy = "idle"`, `daemonIOSchedClass = "idle"` | Nix builds only use spare CPU and disk. |

### Feature toggles (what potato runs)

| Toggle | Value | Notes |
|---|---|---|
| `profile.enable` / `profile.full` | `true` / **`false`** | Common set on, heavy set (gaming, virtualization, ...) off |
| `baseline.packages.apps` / `.dev` | `false` / `false` | No GUI apps (spotify, figma, zoom); no language toolchains |
| `niri.enable` | **true** | Minimal desktop, ly login |
| `universalClipboard.enable` | true | |
| `localsend.enable` | true | LAN file transfer |
| `media` | on, **mpv only** | Jellyfin client, feishin, picard, termusic and vlc are all off |
| `browser` | on, **Firefox only** | Chromium off, since it's too heavy for Broadwell |
| `stt`, `emacs`, `zennotes`, `androidTransfer`, `flatpak`, `hermes` | off | Not needed. Hermes would also need a secret. |
| `kanata` | (profile default: **on**, colemak) | No override, so it's on |

> **Note: staged ≠ working copy.** This file was `git add`ed earlier as a
> fully **headless** version (`niri`, `kanata`, `localsend` and `universalClipboard`
> all `false`, with no battery block, media or browser). It was then edited into
> the current "light server with a minimal desktop" version. The **working
> copy** is what's running. `git add -A` before committing makes sure the
> working copy is what gets committed, not the old staged one.

---

## 3. `devices/laptop/potato/hardware-configuration.nix` (new)

Generated by `nixos-generate-config` on potato. It's identical to
`/etc/nixos/hardware-configuration.nix`. It contains:

- the Broadcom 43xx wifi import;
- the initrd modules (`xhci_pci ahci usb_storage usbhid sd_mod`);
- `kvm-intel`;
- disks by UUID: `/` ext4 `00d08616…`, `/boot` vfat `B5AA-9C95`, swap `45467e7e…`.

Nothing secret is in it. UUIDs are fine to publish.

> ⚠️ **This file will fail CI as it is.** CI runs
> `nix fmt -- --check $(git ls-files '*.nix')`, and this generated file isn't
> nixfmt-formatted:
>
> ```text
> devices/laptop/potato/hardware-configuration.nix: not formatted
> ```
>
> **Fix before pushing:**
>
> ```bash
> nix fmt devices/laptop/potato/hardware-configuration.nix
> ```
>
> This only changes whitespace and layout, never what it does. All the other
> changed `.nix` files already pass.

---

## 4. `home/minimal.nix` (new)

A small Home Manager base for light hosts, used instead of `home/common.nix`:

- `home.username`, `homeDirectory` and `stateVersion = "25.05"`
- `programs.home-manager.enable`
- **git:** editor nvim, name `vksarchy`, email `vks@tutamail.com`, and GitHub
  credentials through `gh auth git-credential`
- **mpv:** your `config/mpv/input.conf` keybinds. This was added after it was
  first staged, when mpv was turned back on.
- **starship** prompt with zsh integration

---

## 5. `home/niri.nix` (modified)

```diff
-    if hostName == "prometheus" then
+    if
+      builtins.elem hostName [
+        "prometheus"
+        "potato"
+      ]
+    then
       ../config/niri/config.laptop.kdl
     else
       ../config/niri/config.desktop.kdl;
```

**Why:** potato is a laptop, so it should get the laptop niri config
(built-in display, touchpad, lid) and not the desktop one written for karuppu.
Using a list means adding tomato later is one line.

---

## 6. `.github/workflows/ci.yml` (modified)

- `matrix.host: [prometheus]` → `[prometheus, potato]`, in the eval job.
- `for host in prometheus; do` → `for host in prometheus potato; do`, in the
  drift job.
- The header comment was reworded. It no longer says "Down to a single host".

**Why:** on every push, CI now checks that potato still evaluates. It also
checks this when nixos-unstable moves, so a break shows up as a red X on GitHub
before you rebuild on the machine.

---

## 7. `README.md` (modified)

- **Hosts table:** prometheus is no longer "the only machine", and there's a
  new `potato` row described as a *light server with a minimal desktop*.
- **Build shape** lists `.#potato`.
- The paragraph about retired hosts was rewritten, and it now explains
  `hmImports`.
- **Build commands** gained `sudo nixos-rebuild switch --flake .#potato`.

---

## 8. New docs (untracked)

| File | Contents | Push it? |
|---|---|---|
| `guide.md` | Step-by-step setup for `tomato`, a second light machine | Optional. Useful on tomato after cloning. |
| `guide-beast.md` | Step-by-step setup for a full gaming desktop | Optional |
| `potato-changes.md` | This review | Probably not. Delete it after pushing, or rename it to `potato-changes.local.md`. `.gitignore` already ignores `*.local.md`. |

---

## 9. Changed on potato but *outside* the repo (won't be pushed)

| What | Where | Notes |
|---|---|---|
| zsh history repaired | `~/.zsh_history` (backup in `~/.zsh_history.bak`) | 120 null bytes from an unclean power-off were removed. ⚠️ Both files contain an `sk-…` API key from your history. Rotate it if it's real, and delete the line. |
| Installer config | `/etc/nixos/configuration.nix` (+ `.bak`) | Not used now that the flake runs the system. It's safe to leave. |
| Build output | `~/nix3/result` symlink | Already in `.gitignore` (`/result`) |

Nothing secret is in the repo changes. No `.age` files or `secrets.nix` were
touched.

---

## 10. Review it yourself

```bash
cd ~/nix3
git status                       # overview
git diff HEAD --stat             # line counts per file
git diff HEAD -- flake.nix       # any single file vs GitHub
git diff                         # working copy vs what's staged (shows the headless→desktop edit)
nix fmt -- --check $(git ls-files '*.nix')   # what CI will run
```

## 11. When you're ready to push

```bash
cd ~/nix3
nix fmt devices/laptop/potato/hardware-configuration.nix   # fix CI formatting
git add -A                                                  # take the working copy, not the stale stage
git reset potato-changes.md                                 # (optional) leave this review out
git status                                                  # last look
git commit -m "potato: add light-server host; guides for tomato and beast"
git push
```

If you'd prefer smaller commits:

1. `flake.nix` (the `hmImports` arg only) + `home/minimal.nix`: "flake: let a
   host replace baseHmImports"
2. `devices/laptop/potato/*` + the potato entry in `flake.nix` + `home/niri.nix`
   + `ci.yml`: "potato: add host"
3. `README.md`, `guide.md`, `guide-beast.md`: "docs: potato, tomato and beast"
