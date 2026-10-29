# Setting up `tomato`: a second potato from this flake

This walks through putting this NixOS config on another old machine, called
`tomato`, set up the same way as `potato`: a light server with a minimal desktop
(niri + Noctalia, Firefox, mpv, localsend), SSH, and Tailscale. Each step says
**what** to do and **why**.

Commands marked **[tomato]** run on the new machine. Commands marked
**[prometheus]** run on your main laptop.

---

## 0. How the pieces fit together

Know this before you touch anything:

```text
flake.nix
 └─ nixosConfigurations.tomato = mkWorkstation { deviceModule = ...; hmImports = [...]; }
       │
       ├─ devices/laptop/tomato/default.nix      ← the only file that is "about" tomato
       │    ├─ hardware-configuration.nix        ← disks, kernel modules (generated on tomato)
       │    └─ modules/profiles/workstation.nix  ← the shared defaults
       │         └─ modules/*.nix                ← one feature each, workstation.<name>.enable
       │
       └─ home-manager for user sid  ← hmImports (minimal.nix, zsh.nix, niri.nix)
```

- **The profile suggests and the device file decides.** Everything in
  `workstation.nix` uses `lib.mkDefault`, so any line you write in
  `tomato/default.nix` wins.
- **`profile.full = false`** turns off the heavy set: gaming, virtualization,
  comms, media, creative, office, ai, browser, torrent and retroshare.
- **`hmImports`** replaces the full Home Manager set (steam, kitty, emacs, ...)
  with the small one that potato uses.

Adding a machine therefore means: a device directory, one entry in `flake.nix`,
and a couple of hostname lists. Nothing else changes.

---

## 1. Check the hardware first

**[tomato]** Boot any live USB (the NixOS ISO is fine) and look at these. The
answers change what goes in the device file.

| Check | Command | Why it matters |
|---|---|---|
| **UEFI or legacy BIOS** | `ls /sys/firmware/efi` (exists means UEFI) | `baseline.nix` uses **systemd-boot**, which works **only with UEFI**. If the machine is legacy BIOS, you must override the bootloader (see §4). |
| CPU vendor | `lscpu \| grep 'Vendor ID'` | Decides Intel or AMD microcode, and whether `thermald` (Intel only) is worth enabling. |
| Battery health | `cat /sys/class/power_supply/BAT*/capacity` and the `energy_full` / `energy_full_design` values | Potato's battery is dead, so it throttles builds and turbo to stop brownouts. Copy that only if tomato's battery is dead too. |
| Wifi chip | `lspci -nn \| grep -i net` | Broadcom chips need firmware. Potato had to turn `enableAllFirmware` off because one blob would not download. |
| RAM / disk | `free -h`, `lsblk` | Builds on unstable need several GB free. 8 GB RAM is comfortable. With 4 GB, plan to build on prometheus (§7b). |
| Ethernet port? | `ip -br link` | Wired is far more reliable than wifi for a server. |

---

## 2. Install base NixOS

**[tomato]** Install from the official NixOS ISO. The graphical installer is
fine. Choose **"No desktop"** and let it erase the disk.

- **Username:** `sid`. The flake hardcodes `sid` everywhere: users, Home Manager
  and the SSH `AllowUsers` list.
- **Hostname:** `tomato`.
- **Partitions:** if you do it by hand, use 1 GB vfat `/boot`, an ext4 `/` for
  the rest, and optionally a swap partition the size of RAM. This matches potato.

Before rebooting into the new system, or right after, edit
`/etc/nixos/configuration.nix` and add:

```nix
nix.settings.experimental-features = [ "nix-command" "flakes" ];
services.openssh.enable = true;
environment.systemPackages = [ pkgs.git ];
```

Then run `sudo nixos-rebuild switch`.

**Why:**
- **Flakes** must be enabled before the flake can be built at all. After the
  first switch, `baseline.nix` keeps them on.
- **SSH** means you can do the rest from prometheus: copy and paste, a real
  keyboard, and your editor.
- **git** is needed to clone the repo.

Write down two things from this machine. You'll need them later:

```bash
grep stateVersion /etc/nixos/configuration.nix   # e.g. "26.11"
cat /etc/ssh/ssh_host_ed25519_key.pub            # only needed for secrets (§6)
```

---

## 3. Make sure you can get in with your key

**[prometheus]**

```bash
ssh-copy-id sid@<tomato-ip>
ssh sid@<tomato-ip>      # must log in with no password prompt
```

**Why:** `modules/ssh.nix` turns off password login and only trusts the key
`vks@tutamail.com`. As soon as the flake is applied, password SSH stops working.
If your key isn't trusted at that moment, you're locked out, and you need a
monitor and keyboard to get back in.

If the key you use on prometheus is *not* the `vks@tutamail.com` one that
`ssh.nix` lists, add it to `users.users.sid.openssh.authorizedKeys.keys` in
`modules/ssh.nix` before you build.

---

## 4. Create the device directory

**[tomato]**, or on prometheus and push:

```bash
git clone https://github.com/vksarchy/nixos.git ~/nix3
cd ~/nix3
mkdir -p devices/laptop/tomato
cp /etc/nixos/hardware-configuration.nix devices/laptop/tomato/
```

**Why copy `hardware-configuration.nix`:** it holds tomato's own disk UUIDs and
kernel modules. If you reuse potato's, the machine won't boot, because it will
look for disks that don't exist. This is the one file you must never copy from
another host.

> Use `devices/desktop/tomato/` instead if tomato is a desktop tower. In that
> case also see §5 about the niri config.

Now create `devices/laptop/tomato/default.nix`. Start from this and keep only
the lines that fit your answers to §1:

```nix
{ lib, ... }:
{
  imports = [
    ./hardware-configuration.nix
    ../../../modules/profiles/workstation.nix
  ];

  config = {
    networking.hostName = "tomato";

    # Fresh install: use the stateVersion the installer wrote (§2), not the
    # 25.05 baseline.nix sets for older machines. It pins defaults for
    # stateful services (databases, etc.); never change it after this.
    system.stateVersion = lib.mkForce "26.11";

    # ── CPU ── keep ONE of these blocks
    # Intel:
    services.thermald.enable = true; # stops thermal throttling surprises
    hardware.cpu.intel.updateMicrocode = true;
    # AMD:
    # hardware.cpu.amd.updateMicrocode = true;

    # ── Only if the battery is dead (copied from potato) ──
    # A dead battery means the charger alone has to cover load spikes, and
    # big builds can cut power. No turbo, and one build job at idle priority.
    # systemd.tmpfiles.rules = [ "w /sys/devices/system/cpu/intel_pstate/no_turbo - - - - 1" ];
    # nix = {
    #   settings = { max-jobs = 1; cores = 2; max-substitution-jobs = 2; };
    #   daemonCPUSchedPolicy = "idle";
    #   daemonIOSchedClass = "idle";
    # };

    # ── Only if the build fails fetching b43Firmware (Broadcom wifi) ──
    # hardware.enableAllFirmware = lib.mkForce false;

    # ── Only if tomato is legacy BIOS, not UEFI ──
    # boot.loader.systemd-boot.enable = lib.mkForce false;
    # boot.loader.efi.canTouchEfiVariables = lib.mkForce false;
    # boot.loader.grub = { enable = true; device = "/dev/sda"; };

    workstation = {
      profile = {
        enable = true;
        full = false; # drop the heavy desktop-class set
      };

      baseline.packages = {
        apps = false; # no spotify/figma/zoom etc.
        dev = false; # no language toolchains until needed
      };

      # Same trimmed common set as potato:
      niri.enable = true; # minimal desktop: niri + noctalia, ly login
      universalClipboard.enable = true;
      stt.enable = false; # whisper speech-to-text: heavy, no use here
      emacs.enable = false;
      zennotes.enable = false;
      localsend.enable = true; # LAN file transfer
      androidTransfer.enable = false;
      flatpak.enable = false;
      hermes.enable = false; # AI agent; also needs a secret (see §6)

      # full = false turns media off; bring back only mpv
      media = {
        enable = true;
        jellyfin = false;
        feishin = false;
        picard = false;
        termusic = false;
        vlc = false;
        mpv = true;
      };

      browser = {
        enable = true;
        chromium = false; # Firefox only; Chromium is heavy on old CPUs
      };

      # Keyboard remap is on by default with colemak. Set "qwerty" if
      # anyone else will type on this machine's built-in keyboard.
      # kanata.layout = "qwerty";
    };
  };
}
```

---

## 5. Wire tomato into the flake

### 5a. `flake.nix`: add the host

Next to `potato` in `nixosConfigurations`:

```nix
tomato = mkWorkstation {
  deviceModule = ./devices/laptop/tomato/default.nix;
  hmImports = [
    ./home/minimal.nix
    ./home/zsh.nix
    ./home/niri.nix
  ];
};
```

**Why `hmImports`:** without it, tomato gets `baseHmImports` (steam, kitty,
emacs, greyline, ...). The NixOS-side toggles don't turn those Home Manager
modules off, so this list is what keeps the user environment small.

### 5b. `home/niri.nix`: laptop or desktop niri config

```nix
builtins.elem hostName [
  "prometheus"
  "potato"
  "tomato"   # add if tomato is a laptop
]
```

**Why:** hosts in this list get `config.laptop.kdl`, which has laptop display,
touchpad and lid bindings. Every other host falls through to
`config.desktop.kdl`. Leave tomato out if it's a desktop.

### 5c. `.github/workflows/ci.yml`: add tomato in two places

```yaml
host: [prometheus, potato, tomato]
```

```bash
for host in prometheus potato tomato; do
```

**Why:** CI evaluates every host on each push and after every input update.
That way you find out a nixpkgs bump broke tomato from a red check, not from a
failed rebuild on the machine itself.

### 5d. Stage the files in git

```bash
git add devices/laptop/tomato flake.nix home/niri.nix .github/workflows/ci.yml
```

**Why:** this is the #1 flake gotcha. **Flakes only see files git tracks.** An
untracked `tomato/default.nix` gives the confusing error
`path '.../devices/laptop/tomato/default.nix' does not exist`. Staging is
enough; you don't need to commit yet.

Check that it evaluates before building anything:

```bash
nix eval .#nixosConfigurations.tomato.config.system.build.toplevel.drvPath
```

---

## 6. Secrets: nothing to do (for now)

With the toggles above, tomato uses **no** agenix secrets. Hermes, Surfshark
and borg backup are all off, so you can skip this section.

If you later turn one of those on, tomato has to be able to decrypt it:

1. **[prometheus]** In `secrets/secrets.nix`, add
   `tomato = "ssh-ed25519 AAAA... root@tomato";`. This is the host key you
   wrote down in §2. Then add `tomato` to `allHosts`.
2. **[prometheus]** `cd secrets && agenix --rekey`. Run it on prometheus,
   because only `sidPrometheus` can decrypt today.
3. Commit, pull on tomato, and rebuild.

**Why:** agenix encrypts each secret to specific SSH host keys. Tomato's key is
brand new, so existing `.age` files mean nothing to it until they're rekeyed.
Activation fails if a secret can't be decrypted. As `secrets.nix` warns, a
reinstall changes the host key, so redo this after any reinstall.

---

## 7. First build

### 7a. Build on tomato (simple)

**[tomato]**

```bash
cd ~/nix3
sudo nixos-rebuild boot --flake .#tomato
sudo reboot
```

**Why `boot` and not `switch` the first time:** `switch` swaps the running
system live. Here that means moving from the installer's config to a full niri
desktop with a new display manager, while you're logged in. `boot` makes it the
next boot entry, and a reboot brings it up cleanly. If it fails to boot, choose
the previous generation in the systemd-boot menu and you're back where you
were.

### 7b. Build on prometheus and push to tomato (for weak or battery-dead machines)

**[prometheus]**

```bash
cd ~/nix3
nixos-rebuild boot --flake .#tomato --target-host sid@tomato --sudo --ask-sudo-password
ssh sid@tomato sudo reboot
```

**Why:** prometheus does all the compiling and downloading, then copies the
finished closure over SSH. Tomato only has to unpack it. This is the right
choice if tomato has little RAM or, like potato, a battery that can't handle
load spikes. Use the Tailscale name (`tomato`) or its LAN IP.

---

## 8. After the first boot

**[tomato]**

```bash
sudo tailscale up            # log in once; the machine is then reachable from anywhere on your tailnet
tailscale ip -4              # note the 100.x address
whereami                     # zsh alias, should print "tomato"
```

**Why Tailscale:** `baseline.nix` already runs `tailscaled`, but it starts
logged out. Once you log in, you can SSH to `tomato` from anywhere without
opening router ports. On potato it's still logged out.

Then commit everything:

```bash
git add -A && git commit -m "tomato: add host" && git push
```

### Optional, but worth it for a machine that stays on

These are **not** in potato's config. Add them to `tomato/default.nix` only if
you want tomato to behave more like an appliance:

```nix
# Closing the lid suspends by default, which kills a server. Ignore it.
services.logind.settings.Login = {
  HandleLidSwitch = "ignore";
  HandleLidSwitchExternalPower = "ignore";
};

# Wifi power saving can cause laggy SSH and dropouts.
networking.networkmanager.wifi.powersave = false;
```

---

## 9. Day-to-day

| Task | Command (from `~/nix3` on tomato) |
|---|---|
| Rebuild after a change | `re` (alias for `sudo nixos-rebuild switch --flake .#tomato`) or `nre` (uses `nh`) |
| Try a change without making it the boot default | `sudo nixos-rebuild test --flake .#tomato` |
| Update inputs | `nix flake update`, then rebuild. Better to do it on prometheus and let CI check every host. |
| Undo a bad rebuild | `sudo nixos-rebuild switch --rollback`, or pick an older generation at boot |
| Free disk space | Automatic weekly GC already keeps 7 days. Manual: `sudo nix-collect-garbage --delete-older-than 7d` |

Keep **one repo, many hosts:** make changes on prometheus, push, then on tomato
run `git pull && re`. Settings shared by every host go in `modules/`. Settings
only tomato needs go in `devices/laptop/tomato/default.nix`.

---

## 10. Troubleshooting

| Symptom | Cause / fix |
|---|---|
| `path '.../tomato/default.nix' does not exist` | File not staged in git: `git add` it (§5d). |
| Build fails downloading `b43-firmware` | Broadcom legacy blob. Set `hardware.enableAllFirmware = lib.mkForce false;` |
| Machine powers off mid-build, nothing in the journal | Brownout from a dead battery. Use the throttle block from §4, or build on prometheus (§7b). |
| Doesn't boot: "no bootable device" | Legacy BIOS machine with systemd-boot. Use the GRUB override in §4. |
| Boots to emergency shell, can't find root | `hardware-configuration.nix` came from another machine. Regenerate it on tomato with `nixos-generate-config --show-hardware-config`. |
| SSH refuses after switch | Your key isn't in `modules/ssh.nix`, or the username isn't `sid`. Fix it at the console. |
| Activation fails on `agenix` | A module that needs a secret got enabled. Do §6 or turn the module off. |
| Keyboard types gibberish | Kanata is remapping to colemak. Set `workstation.kanata.layout = "qwerty";` |
| `zsh: corrupt history file` | Unclean power-off. Run `cp ~/.zsh_history{,.bak}; tr -d '\000' < ~/.zsh_history.bak > ~/.zsh_history` |

---

## Checklist

- [ ] §1 hardware checked: UEFI? CPU vendor? battery? wifi chip?
- [ ] §2 NixOS installed as `sid@tomato` with flakes, SSH and git
- [ ] §3 key login works from prometheus
- [ ] §4 `devices/laptop/tomato/` with **its own** `hardware-configuration.nix` and `default.nix`
- [ ] §5 `flake.nix`, `home/niri.nix` and `ci.yml` updated; files `git add`ed; `nix eval` passes
- [ ] §7 `nixos-rebuild boot`, then reboot
- [ ] §8 `tailscale up`, commit and push
