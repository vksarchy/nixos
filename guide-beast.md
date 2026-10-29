# Setting up `beast`: a full-power gaming machine from this flake

This is the opposite of `guide.md` (tomato). Tomato is a light server with
everything trimmed. `beast` is a powerful desktop with **everything on**:
gaming (Steam, Proton, Lutris, Bottles, GameMode, MangoHud), virtualization,
comms, media, creative, office, AI tools and torrents, plus GPU tuning.

> `beast` is a placeholder. Use whatever hostname you like and replace it
> everywhere below.

Commands marked **[beast]** run on the new machine. Commands marked
**[prometheus]** run on your main laptop.

---

## 0. How "all on" works here

`modules/profiles/workstation.nix` has two dials:

| Dial | Default | What it turns on |
|---|---|---|
| `workstation.profile.enable` | off | **Common set:** baseline, niri + noctalia, kanata, nixvim, yazi, tmux, zennotes, emacs, localsend, android transfer, STT (whisper), polkit, SSH, **hermes**, flatpak |
| `workstation.profile.full` | **true** | **Heavy set:** gaming, virtualization, comms, media, creative, office, ai, browser, torrent, retroshare |

So a beast is mostly the **absence** of overrides: `profile.enable = true`, and
`full` stays at its default of `true`. That's exactly what `prometheus` does.
It's your only "full" host today, so it's the reference for everything below.

The two Home Manager differences:

- **No `hmImports` override** in `flake.nix`, so beast gets the full
  `baseHmImports`: `common.nix`, `zsh.nix`, `niri.nix`, `steam.nix`,
  `greyline.nix` and emacs.
- Potato and tomato use the small `minimal.nix` set instead.

What the flake **doesn't** have yet is anything for a **discrete GPU**.
Prometheus is an AMD APU. That part (§4) is the main new work for a gaming PC.

---

## 1. Check the hardware first

**[beast]** From a live USB:

| Check | Command | Why it matters |
|---|---|---|
| **UEFI** | `ls /sys/firmware/efi` | `baseline.nix` uses systemd-boot, which is **UEFI only**. Any modern gaming board is UEFI. Turn off CSM/legacy mode in the BIOS if it's on. |
| **Secure Boot** | BIOS setting | Turn it **off**. NixOS with systemd-boot doesn't sign the kernel out of the box, and NVIDIA's kernel module won't load with Secure Boot on. |
| **GPU vendor** | `lspci -nn \| grep -Ei 'vga\|3d'` | AMD and NVIDIA need completely different setup (§4). Intel Arc is close to AMD (Mesa, nothing extra). |
| CPU vendor | `lscpu \| grep 'Vendor ID'` | Decides Intel or AMD microcode. |
| RAM | `free -h` | Big games under Proton/Bottles can use 8+ GB. Prometheus OOM-killed EU5 with 14 GB and no swap, so plan swap (§4). |
| Disks | `lsblk` | Games are huge. Consider a separate games disk mounted at `/games` or `~/Games` (§4). |
| Monitor | refresh rate and resolution | niri's `config.desktop.kdl` may need an `output` block for 144 Hz and up (§5). |

---

## 2. Install base NixOS and get SSH working

These steps are the same as tomato, so follow **`guide.md` §2 and §3**:

1. Install from the ISO with user `sid` and hostname `beast`.
2. Add flakes, `services.openssh.enable = true` and git to
   `/etc/nixos/configuration.nix`, then run `nixos-rebuild switch`.
3. Write down the `stateVersion` and `/etc/ssh/ssh_host_ed25519_key.pub`.
4. Run `ssh-copy-id sid@beast` from prometheus. It **must** work before the
   flake turns password login off.

Partitioning tip for a beast: 1 GB `/boot`, ext4 or btrfs `/`, and **no swap
partition**. Use zram plus a swapfile, which is easier to resize (§4).

---

## 3. Secrets: the one thing "all on" forces you to deal with

The common set enables **hermes** (the AI agent gateway). `modules/hermes.nix`
has an assertion: if hermes is on and it has no `environmentFiles`, **the build
fails**. Pick one of these:

**A. Skip it for now (easiest):**

```nix
workstation.hermes.enable = false;
```

**B. Give beast the secrets** (same as prometheus):

1. **[prometheus]** In `secrets/secrets.nix`, add
   `beast = "ssh-ed25519 AAAA... root@beast";`. This is the host key from §2.
   Then add `beast` to `allHosts`.
2. **[prometheus]** `cd secrets && agenix --rekey`, then commit and push.
3. In beast's device file, copy the `age.secrets.hermes-env` block and
   `workstation.hermes.environmentFiles` from `devices/laptop/prometheus/default.nix`.
   Do the same for the Surfshark block if you want the VPN.

**Why:** agenix encrypts each secret to specific machines' SSH host keys.
Beast's key is new, so nothing can be decrypted until you rekey. Do A first, get
the machine running, and come back for B.

---

## 4. Create the device directory

```bash
cd ~/nix3
mkdir -p devices/desktop/beast
cp /etc/nixos/hardware-configuration.nix devices/desktop/beast/   # from beast, never another machine
```

**Why `desktop/`:** it's a tower. Using a hostname that **isn't** in the laptop
list in `home/niri.nix` means niri automatically uses `config.desktop.kdl`, with
no laptop lid or touchpad bindings.

Create `devices/desktop/beast/default.nix`:

```nix
{
  config,
  lib,
  pkgs,
  ...
}:
{
  imports = [
    ./hardware-configuration.nix
    ../../../modules/profiles/workstation.nix
  ];

  config = {
    networking.hostName = "beast";

    # Fresh install: the installer's value (see guide.md §2). Never change later.
    system.stateVersion = lib.mkForce "26.11";

    # ── CPU ── keep one
    hardware.cpu.amd.updateMicrocode = true;
    # hardware.cpu.intel.updateMicrocode = true;

    # ── GPU ── keep ONE of the two blocks below ───────────────────────────

    # ▸ AMD (RX 5000 and newer) or Intel Arc
    # Mesa (RADV) is the Vulkan driver Proton wants. It's open source and in
    # the kernel, so nothing extra is needed. enable32Bit is what lets 32-bit
    # games and Steam itself run (gaming.nix sets it too; explicit is fine).
    hardware.graphics = {
      enable = true;
      enable32Bit = true;
    };
    hardware.amdgpu.initrd.enable = true; # GPU up at boot: no flicker/late modeset
    # services.lact.enable = true;        # GUI for fan curves / power limit / OC

    # ▸ NVIDIA (GTX 16xx / RTX 20xx and newer)
    # hardware.graphics = { enable = true; enable32Bit = true; };
    # # videoDrivers is still how NixOS picks the NVIDIA kernel module, even on Wayland.
    # services.xserver.videoDrivers = [ "nvidia" ];
    # hardware.nvidia = {
    #   # Open kernel modules: recommended by NVIDIA for Turing (RTX 20) and
    #   # newer, and required on recent drivers. Set false only for GTX 10xx/older.
    #   open = true;
    #   modesetting.enable = true;  # required for any Wayland compositor (niri)
    #   powerManagement.enable = true; # saves VRAM on suspend, so no corrupted screen after resume
    #   nvidiaSettings = true;
    #   package = config.boot.kernelPackages.nvidiaPackages.stable;
    # };
    # # baseline.nix uses the *latest* kernel. NVIDIA's driver sometimes lags
    # # behind it and the build fails. If that happens, fall back to LTS:
    # # boot.kernelPackages = lib.mkForce pkgs.linuxPackages;

    # ── Memory: zram + swapfile (lesson learned on prometheus) ──
    # Big Proton/Bottles games can OOM. zram absorbs hot pages cheaply, and
    # the swapfile is real overflow. See prometheus/default.nix for the full story.
    zramSwap = {
      enable = true;
      algorithm = "zstd";
      memoryPercent = 25;
      priority = 100;
    };
    swapDevices = [
      {
        device = "/var/lib/swapfile";
        size = 16 * 1024; # MiB
        priority = 10;
      }
    ];
    boot.kernel.sysctl = {
      "vm.swappiness" = 180; # zram has no seek cost, so swap early
      "vm.page-cluster" = 0;
      # Some games (Star Citizen, Hogwarts Legacy, CS2) and anti-cheat
      # expect a high map count. SteamOS ships this value.
      "vm.max_map_count" = 2147483642;
    };

    # ── Desktop: never suspend on idle, it's a tower ──
    services.logind.settings.Login.IdleAction = "ignore";

    # ── Optional: separate games disk ──
    # fileSystems."/games" = {
    #   device = "/dev/disk/by-uuid/<uuid from blkid>";
    #   fsType = "ext4";
    #   options = [ "nofail" ]; # boot even if the disk is missing
    # };

    workstation = {
      profile.enable = true; # full = true by default: everything on

      # Hermes needs a secret: off until §3 option B is done
      hermes.enable = false;

      # Opt-in pieces that aren't in the profile (prometheus has these):
      books.enable = true;
      # jellyfinServer = { enable = true; libraries.videos = "/home/sid/Videos"; ... };
      # virtualization.windowsVm.enable = true;  # ~30 GB disk; see prometheus

      # Gaming is all on by default (steam, remotePlay, dedicatedServer,
      # lutris, gamemode, mangohud, bottles, vulkan, pokerth). To trim:
      # gaming.pokerth = false;

      # Kanata remaps every keyboard to colemak. "qwerty" if you game on a
      # normal keyboard and want WASD where it's printed.
      # kanata.layout = "qwerty";
    };

    # ── Extra gaming bits not in modules/gaming.nix ──
    programs.steam = {
      gamescopeSession.enable = true; # "Steam Big Picture" session in the ly login menu
      extraCompatPackages = [ pkgs.proton-ge-bin ]; # Proton-GE: fixes video codecs / some games
    };
    programs.gamescope = {
      enable = true;
      capSysNice = true; # lets gamescope raise its own priority
    };
    environment.systemPackages = with pkgs; [
      protonup-qt # manage extra Proton versions from a GUI
      protontricks # winetricks for Steam games
      heroic # Epic / GOG launcher
    ];
  };
}
```

### Why each gaming piece is there

| Piece | Where | Why |
|---|---|---|
| `programs.steam` | `gaming.nix` | Steam's FHS sandbox. Plain `pkgs.steam` in systemPackages **doesn't** work on NixOS. It also opens the firewall for Remote Play and dedicated servers. |
| `hardware.graphics.enable32Bit` | `gaming.nix` + device | Steam and most Proton games are 32-bit or use 32-bit libraries. Without it you get "glXChooseVisual failed" or games that won't start. |
| GameMode | `gaming.nix` | Raises CPU governor and priority while a game runs. Add `gamemoderun %command%` to a game's Steam launch options. |
| MangoHud | `gaming.nix` | FPS and frame-time overlay. Add `mangohud %command%` to launch options. |
| Lutris / Bottles | `gaming.nix` | Non-Steam games through Wine. Bottles is what runs EU5 on prometheus. |
| Proton-GE | device | Community Proton with extra fixes. Pick it per game in Steam → Properties → Compatibility. |
| gamescope session | device | A console-like Steam session you can pick at the ly login screen. Good for controllers and TVs. |
| `vm.max_map_count` | device | Avoids crashes in games that map a lot of memory. |
| zram + swapfile | device | Stops the OOM killer from taking out the game (and Bottles with it). |

> `home/steam.nix` contains a tty1 → gamescope autostart in **bash**'s init.
> Your login shell is zsh, so it never runs. It's harmless, but don't expect it
> to do anything.

---

## 5. Wire beast into the flake

**`flake.nix`**, in `nixosConfigurations`:

```nix
beast = mkWorkstation {
  deviceModule = ./devices/desktop/beast/default.nix;
  # no hmImports: full baseHmImports (steam.nix, greyline, emacs, ...)
};
```

**`home/niri.nix`**: don't add beast to the laptop list. Then **check
`config/niri/config.desktop.kdl`**. It was written for the retired `karuppu`
desktop and has a single `output "DP-2" { mode "1920x1080@143.981" }` block
(around line 378) for karuppu's monitor. Run `niri msg outputs` on beast once
it's up and set your monitor's name and refresh rate, for example
`mode "2560x1440@165.000"`. Otherwise it may run at 60 Hz.

**`.github/workflows/ci.yml`**: add `beast` to both host lists (the `matrix`
and the `for host in ...` loop).

**Stage the files**, because flakes ignore untracked files:

```bash
git add devices/desktop/beast flake.nix .github/workflows/ci.yml
nix eval .#nixosConfigurations.beast.config.system.build.toplevel.drvPath
```

---

## 6. First build

**[beast]**:

```bash
cd ~/nix3
sudo nixos-rebuild boot --flake .#beast
sudo reboot
```

**Why `boot`:** the first switch installs a new display manager, a GPU driver
and a desktop. A clean reboot is far safer than doing that live. If it doesn't
come up, pick the previous generation in the systemd-boot menu.

The full set is a **big** download (Steam runtime, LibreOffice, GIMP, OBS,
Lutris, ...). On a beast, building locally is fine. It's the opposite of
potato.

---

## 7. After the first boot

**[beast]**

```bash
whereami                    # → beast
sudo tailscale up           # remote access, Steam Remote Play over the tailnet
vulkaninfo --summary        # should list your real GPU, not "llvmpipe"
nvidia-smi                  # NVIDIA only: driver loaded?
```

If `vulkaninfo` shows **llvmpipe**, you're on software rendering and the GPU
driver didn't load. Recheck §4. On NVIDIA, the usual causes are Secure Boot
being on or a kernel that's too new.

**Steam, first launch:**

1. Settings → Compatibility → **Enable Steam Play for all other titles**, and
   choose the newest Proton.
2. For a heavy game, use launch options like:
   `gamemoderun mangohud %command%`
3. Check a game on [ProtonDB](https://www.protondb.com) before buying.
   Kernel-level anti-cheat (Valorant, some Battlefield and CoD titles) doesn't
   work on Linux at all.

Then commit everything:

```bash
git add -A && git commit -m "beast: add host" && git push
```

---

## 8. Things that go wrong on gaming machines

| Symptom | Fix |
|---|---|
| Build fails in `nvidia-x11` / kernel module | The latest kernel is too new for the driver. Set `boot.kernelPackages = lib.mkForce pkgs.linuxPackages;` |
| Black screen after login on NVIDIA | `hardware.nvidia.modesetting.enable = true` is missing, or Secure Boot is on. |
| niri uses huge VRAM on NVIDIA | A known NVIDIA driver heap issue with Wayland compositors. The niri wiki's NVIDIA page has an application-profile fix (`GLVidHeapReuseRatio`). |
| Game won't start, 32-bit errors | Check `hardware.graphics.enable32Bit = true`. |
| Game freezes, then Steam or Bottles disappears | OOM. Check `journalctl -k \| grep -i oom`. Raise the swapfile size or zram percentage. |
| Stuck at 60 Hz | Set the `output` block in `config.desktop.kdl` (§5). |
| Keys are wrong in games | Kanata colemak. Set `workstation.kanata.layout = "qwerty"`. |
| Build fails: hermes `environmentFiles is empty` | Do §3 (A or B). |
| Steam games on a second disk don't show up | Mount the disk with `fileSystems` in nix (not by hand), then add the folder in Steam → Settings → Storage. |

---

## Checklist

- [ ] §1 UEFI on, **Secure Boot off**, GPU vendor known
- [ ] §2 NixOS installed as `sid@beast`, flakes + SSH + git, key login works
- [ ] §3 `hermes.enable = false` (or secrets rekeyed for beast)
- [ ] §4 `devices/desktop/beast/` with its **own** `hardware-configuration.nix`; exactly **one** GPU block kept
- [ ] §5 `flake.nix` + `ci.yml` updated, niri monitor `output` set, files `git add`ed, `nix eval` passes
- [ ] §6 `nixos-rebuild boot`, then reboot
- [ ] §7 `vulkaninfo` shows the real GPU; Steam Play on; `tailscale up`; commit and push
