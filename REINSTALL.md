# Reinstalling NixOS on `prometheus` — whole disk, single OS

Wipe `/dev/nvme0n1` completely and give all 476.9 GiB to NixOS, destroying the
bare-metal Windows install and the leftover Omarchy ESP in the process.

> **This file is untracked, by choice.** It will therefore stop existing the
> moment this disk is wiped — exactly like `BOOTSTRAP.local.md`, which is
> gitignored via `*.local.md`. So **§2 copies it onto the keyring USB stick**,
> and you read it from there (or from your phone) while the laptop sits at an
> installer prompt. If you later change your mind, it is safe to commit: the
> only fingerprint quoted is a *public* key that has been in
> `secrets/secrets.nix` since October, and wifi passwords, PATs and
> passphrases are referred to but never written down.

Read it start to finish before you touch anything. The sections before
[§7](#7-point-of-no-return) are all reversible; nothing after it is.

---

## 0. Why reinstall, and what you get back

Current layout of the 512 GB WD PC SN740 (`/dev/nvme0n1`, 476.9 GiB usable):

| Part | Size | FS | Label | What it is |
|---|---|---|---|---|
| `p1` | 1 GiB | vfat | `EFI` | current NixOS ESP → `/boot` |
| `p2` | 16 MiB | ext4 | `root` | "Microsoft reserved partition" leftover |
| `p3` | **255 GiB** | ntfs | — | bare-metal Windows |
| `p4` | 1023 MiB | ntfs | `WinRE` | Windows recovery |
| `p5` | **2 GiB** | vfat | `OMARCHY_EFI` | leftover Omarchy ESP |
| `p6` | 217.9 GiB | ext4 | `root` | NixOS `/` — **89% full, 23 GiB free** |

Target layout:

| Part | Size | FS | Label | Mount |
|---|---|---|---|---|
| `p1` | 2 GiB | vfat | `BOOT` | `/boot` |
| `p2` | ~474.9 GiB | ext4 | `nixos` | `/` |

Net gain: **~258 GiB reclaimed** from Windows + Omarchy, and root goes from
217.9 GiB (23 GiB free) to ~475 GiB. That solves the thing that has been
quietly shaping decisions for weeks — the Windows VM was gated on disk
pressure, Jellyfin transcodes land in `/var/cache/jellyfin` on the same
filesystem as the 16 GiB swapfile, and `windowsVm` carries a comment saying
"/ on this box is already at 80%".

### You cannot have literally zero partitions

This is a UEFI machine with `boot.loader.systemd-boot.enable = true`. Firmware
can only load a bootloader from a FAT32 EFI System Partition, so the minimum is
two partitions: ESP + root. "No partition" here means *no other operating
system* — one ESP, one root, nothing else. That is what this document does.

### Why ext4 and not btrfs

Keep ext4. Three concrete reasons, not inertia:

1. `swapDevices = [{ device = "/var/lib/swapfile"; size = 16384; }]` in
   `devices/laptop/prometheus/default.nix`. A swapfile on btrfs needs its own
   NOCOW, uncompressed, non-snapshotted subvolume, and getting it wrong fails
   at *activation*, not at build. On ext4 the existing declaration just works.
2. Nothing in the config wants snapshots. There is no `btrfs` tooling, no
   snapper, no impermanence setup. Snapshots would be a new thing to learn and
   maintain during a reinstall, which is the worst possible time.
3. ext4 keeps `hardware-configuration.nix` a six-line file.

If you ever do want btrfs + snapshots, do it as its own project on a day when
the machine is already working.

### One ext4 tuning choice worth making

`mkfs.ext4` reserves 5% of the filesystem for root, to keep a full disk
recoverable and limit fragmentation. On a 475 GiB partition that is **~24 GiB
you can never use**. Drop it to 1% with `-m 1` and you still have ~4.7 GiB of
reserve, which is ample for a desktop root. The command in [§8](#8-partition-and-format)
already includes this.

---

## 1. Decide what dies with `p3`

255 GiB of bare-metal Windows is about to go. Mount it read-only and look
before you believe there is nothing in it:

```bash
sudo mkdir -p /mnt/oldwin
sudo mount -o ro /dev/nvme0n1p3 /mnt/oldwin
sudo du -shx /mnt/oldwin/Users/* 2>/dev/null | sort -rh | head
sudo ls -la /mnt/oldwin/Users/
```

Look specifically in `Users/<name>/{Desktop,Documents,Downloads,Pictures}` and
`AppData/Roaming` for anything with no other copy. When satisfied:

```bash
sudo umount /mnt/oldwin
```

Also note: the Windows 11 you actually use is the **libvirt guest**, not this
partition — `workstation.virtualization.windowsVm` with its qcow2 at
`/var/lib/libvirt/images/win11.qcow2`. That one is preserved in
[§4](#4-back-up-system-state-root). This bare-metal install is the one being
destroyed.

`/home/sid/new omarchy` (4.9 GiB) is the other leftover from that era. Decide
now whether it comes along; the exclude list in [§3](#3-back-up-home) keeps it
by default.

---

## 2. The keyring: the one step that makes this reinstall different

The 2026-10-09 reinstall is why `anthropic-key` is still commented out in
`devices/laptop/prometheus/default.nix`, why `workstation.backup.enable = false`,
and why `secrets/secrets.nix` carries a paragraph about `sidPrometheus` being
a replacement for a user key the reinstall ate. All of that was one lost file.

A reinstall generates a new `/etc/ssh/ssh_host_ed25519_key`. Every `.age` file
is encrypted *to the old one*, agenix decrypts during activation under `set -e`,
so a host that lost its key cannot `nixos-rebuild switch` at all — only
`build`. **Copy the host keys off the disk and back onto the new install, and
none of that happens.** No rekey, no disabled options, no SSH host-identity
warnings on karuppu.

This host's current key is a recipient of every live secret:

```
ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKEV3neuzTdeClOG8is0ttcIAqjeeg38iRPTqb9GSXYb root@prometheus
```

That exact string is `secrets/secrets.nix` line 16. Verify before you trust it:

```bash
cat /etc/ssh/ssh_host_ed25519_key.pub
grep 'root@prometheus' /home/sid/nixos/secrets/secrets.nix
# the AAAA... body must be byte-identical
```

### Build the keyring

Everything in it is tiny (a few KB) and everything in it is unrecoverable.

```bash
KR=/run/media/sid/BACKUP/prometheus-keyring      # adjust mount point
sudo install -d -m 0700 "$KR"

# Host keys -- what agenix decrypts with, and SSH's machine identity
sudo cp -a /etc/ssh/ssh_host_* "$KR/"

# machine-id -- journal continuity across the reinstall
sudo cp -a /etc/machine-id "$KR/"

# Your user key: the sidPrometheus age recipient, regenerated 2026-10-12
# after the last reinstall ate the original. Losing it again means you
# cannot run `agenix -e` on this machine.
install -m 0700 -d "$KR/sid-ssh"
cp -a /home/sid/.ssh/id_ed25519 /home/sid/.ssh/id_ed25519.pub \
      /home/sid/.ssh/known_hosts "$KR/sid-ssh/"

# gh token -- what the Home Manager credential helper pushes with
install -m 0700 -d "$KR/gh"
cp -a /home/sid/.config/gh/hosts.yml /home/sid/.config/gh/config.yml "$KR/gh/"

# Wifi PSKs, including the home network you need during the install
sudo cp -a /etc/NetworkManager/system-connections "$KR/"

# GnuPG
cp -a /home/sid/.gnupg "$KR/"

# Untracked notes -- these exist nowhere but this disk. REINSTALL.md is
# named explicitly because it is not a *.local.md file; check the output of
# `git -C /home/sid/nixos status --short` for anything else untracked that
# you care about.
cp -a /home/sid/nixos/*.local.md /home/sid/nixos/REINSTALL.md "$KR/"

sudo chown -R root:root "$KR"
sudo chmod -R go-rwx "$KR"
sudo find "$KR" -type f -exec ls -l {} \;
```

### Keep two copies, and encrypt the off-site one

These are private keys. On removable media you keep in your hand, plain is
fine. Anywhere else, wrap it:

```bash
nix-shell -p age --run '
  sudo tar -C /run/media/sid/BACKUP -cf - prometheus-keyring \
    | age -p > /run/media/sid/BACKUP/prometheus-keyring.tar.age
'
# Decrypt later with: age -d -o keyring.tar prometheus-keyring.tar.age
```

Use a passphrase you can retrieve from your password manager *without this
laptop*. Put the encrypted tarball on a second USB stick. Do not put the
plain directory in cloud storage.

### While you are here: fix `anthropic-key`

Preserving the host key keeps `surfshark-key` and `hermes-env` working. It does
**not** fix `anthropic-key.age` — that file was encrypted before the 2026-10-09
reinstall and no current key can read it, which is exactly why it is commented
out. Preserving a key that was never a recipient changes nothing.

The fix is a rekey from `karuppu`, which holds the `myUser` private key. Do it
*before* the reinstall so the fresh install comes up with a complete secret set:

```bash
# on karuppu
cd ~/nixos && git pull
cd secrets && agenix --rekey
git commit -am "rekey secrets: grant prometheus a decryptable anthropic-key"
git push
```

Then on prometheus, `git pull` and uncomment the `age.secrets.anthropic-key`
block plus `workstation.backup.enable`. Confirm with a `nixos-rebuild switch`
*now*, on the old install — if it fails, you want to know while you still have
a working system, not at a bare installer prompt.

`borg.prometheus.age` is encrypted to a retired key only and nothing in the
flake references it; `agenix --rekey` will fail on it. Regenerate the
passphrase or move the file to `secrets/archive/`.

---

## 3. Back up `/home`

79 GiB total. Measured breakdown:

| Path | Size | Verdict |
|---|---|---|
| `Videos/` | 32 GiB | **keep** — the Jellyfin library |
| `.local/share/` | 19 GiB | partly, see below |
| `Downloads/` | 13 GiB | **keep** — includes `Downloads/Epubs`, the borg source |
| `new omarchy/` | 4.9 GiB | your call |
| `Dev-Projects/` | 3.2 GiB | **keep** |
| `.config/` | 1.4 GiB | **keep** — see the note below |
| `.var/` | 1.4 GiB | **keep** — 1.2 GiB is the Zen browser flatpak profile |
| `.cache/` | 1.3 GiB | skip |
| `py-playground/` | 1.3 GiB | **keep** |
| `.tmp_be92dfa8…/` | 885 MiB | skip |
| `.paradoxlauncher/` | 799 MiB | keep if you want EU V launcher state |
| `Obsidian/` | 714 MiB | **keep** |
| `.npm/` | 96 MiB | skip |
| `.claude/` + `.claude.json` | 76 MiB | **keep** |

Inside `.local/share/`: `Steam` 9.5 GiB, `bottles` 4.8 GiB, `Trash` 2.4 GiB,
`webapps` 1.6 GiB, `umu` 667 MiB, `Paradox Interactive` 151 MiB,
`qBittorrent` 8.2 MiB.

Keep `bottles` — it holds the EU V prefix and anything installed into it, and
it is not re-downloadable. Keep `Steam/userdata` and `Steam/config` (saves,
logins) but skip `Steam/steamapps` (9 GiB of re-downloadable game data).

Inside `.config/`: `emacs` 722 MiB (Doom's compiled cache — regenerable with
`doom sync`, but restoring saves a long first boot), `chromium` 303 MiB,
`mozilla` 166 MiB, `opencode` 63 MiB, `obsidian` 57 MiB, `discord` 45 MiB,
`thunderbird` 5 MiB (**mail**), `syncthing` 3.8 MiB (**device identity — lose
it and you re-pair every device**), `via-nativia` 3.2 MiB (keyboard layouts).

### Exclude list

```bash
cat > /home/sid/.reinstall-exclude <<'EOF'
.cache/
.local/share/Steam/steamapps/
.local/share/Trash/
.local/share/umu/
.npm/
.tmp_*/
.zcompdump*
EOF
```

### The copy

```bash
DEST=/run/media/sid/BACKUP        # adjust
mkdir -p "$DEST/home-sid"
rsync -aAXH --info=progress2 --exclude-from=/home/sid/.reinstall-exclude \
      /home/sid/ "$DEST/home-sid/"
```

`-a` archive, `-A` ACLs, `-X` xattrs, `-H` hardlinks. Expect ~62 GiB and a
while — on USB 3 at ~120 MB/s, roughly 10 minutes; on USB 2 at ~35 MB/s,
closer to half an hour.

### A note on restoring `.config` later

Home Manager owns a scattering of files under `~/.config` (`starship.toml`,
`eza/theme.yml`, `fuzzel/`, `fastfetch/`, `mpv/input.conf`, `yt-dlp/config`,
`wireplumber/…`, `zathura/zathurarc`, `doom`). Those are nix store symlinks.
Restoring real files over them is safe — `backupFileExtension = "backup"` in
`flake.nix` makes HM move anything in its way to `<name>.backup` rather than
fail — but you will get a crop of `.backup` files. That is cosmetic, not
damage. Nothing is lost either way.

---

## 4. Back up system state (root)

Stop the services first, or you copy half-written databases:

```bash
# Shut the Windows guest down cleanly from inside the guest, then:
sudo virsh -c qemu:///system list --all
sudo systemctl stop jellyfin libvirtd
```

### The small stuff

```bash
sudo tar -C / --numeric-owner -cpf "$DEST/prometheus-system-state.tar" \
  var/lib/bluetooth \
  var/lib/tailscale \
  var/lib/jellyfin
```

- `var/lib/bluetooth` — pairings. Restoring it means the Woburn and the Corne
  reconnect without re-pairing.
- `var/lib/tailscale` — node identity and auth state. Restore it and the
  machine rejoins the tailnet with the same `100.x.y.z` and no `tailscale up`.
  Lose it and you re-auth and get a new address, which matters because
  `trustedSubnets` is a CIDR, not a host.
- `var/lib/jellyfin` — users, the configured libraries, playback positions,
  and the metadata cache. Restoring it means the phone app keeps working with
  no re-setup. (`/srv/media` is declarative — `systemd.tmpfiles` plus
  `BindReadOnlyPaths` recreate it — so there is nothing to back up there.)

### The Windows guest

Three pieces, and **all three or none**:

```bash
mkdir -p "$DEST/libvirt"
# Sparse qcow2 -- -S keeps it sparse instead of writing out 64 GiB of zeros
sudo rsync -aAX -S --info=progress2 \
  /var/lib/libvirt/images/win11.qcow2 "$DEST/libvirt/"
sudo rsync -aAX /var/lib/libvirt/qemu/nvram/win11_VARS.fd "$DEST/libvirt/"
sudo rsync -aAX /var/lib/libvirt/swtpm/8f3d00e8-e646-4215-8f59-a96f5e06f033 \
  "$DEST/libvirt/swtpm-8f3d00e8/"
```

The qcow2 alone is not enough. `win11_VARS.fd` is the guest's UEFI variable
store — its Secure Boot keys and boot entry. The swtpm directory is the
emulated TPM's state, keyed by the domain UUID pinned in
`modules/virtualization.nix` (`8f3d00e8-e646-4215-8f59-a96f5e06f033`). **If
BitLocker is enabled inside the guest, losing the swtpm state means the guest
never boots again** — the key is sealed to that TPM and there is no recovering
it from the qcow2. If you are not sure whether BitLocker is on, check inside
the guest before you wipe, or export a recovery key.

Expect ~25–30 GiB for the qcow2.

### What *not* to back up

`/var/lib/swapfile` is 16 GiB of swap, recreated declaratively. Skip it.
`/nix/store` is 51 GiB and entirely reproducible from the flake. Skip it — but
see the optional cache trick in [§5](#5-optional-seed-a-local-binary-cache).

---

## 5. Optional: seed a local binary cache

The first `nixos-install` rebuilds the whole system closure from scratch. On
the Realtek wifi (see [§7](#7-point-of-no-return) for why that is a sore point)
that is a slow, failure-prone download. You can carry it on the backup drive
instead:

```bash
cd /home/sid/nixos
SYS=$(nix build --no-link --print-out-paths \
        .#nixosConfigurations.prometheus.config.system.build.toplevel)
echo "$SYS"
nix copy --to "file://$DEST/nix-cache" "$SYS"
du -shx "$DEST/nix-cache"
```

Then in [§11](#11-get-the-repo-onto-mnt-then-install) add:

```
--option extra-substituters "file:///mnt/backup/nix-cache" \
--option require-sigs false
```

`require-sigs false` is needed because locally built paths are unsigned. It is
safe here: the "untrusted" cache is a directory you created ten minutes ago.

Do this *last*, after the config is final — a cache for a closure you then
change is dead weight.

---

## 6. Freeze the config and the lock

Reinstall onto the exact inputs you know work. Do **not** `nix flake update`
as part of this; a reinstall plus a few hundred package bumps gives you two
variables and one symptom.

```bash
cd /home/sid/nixos
git status --short                 # must be clean
nix flake check
nixos-rebuild build --flake .#prometheus   # must succeed
rm -f result
git log --oneline -1
git push                           # second copy of the repo, off this disk
```

Write the commit hash down. If the fresh install misbehaves, "is it the same
tree?" should be a one-second question.

---

## 7. Point of no return

Everything from here destroys data. Before continuing, all of the following
must be true:

- [ ] `p3` inspected; nothing irreplaceable left in the Windows install
- [ ] keyring built, **two copies**, one of them encrypted and off this disk
- [ ] host public key in the keyring matches `secrets/secrets.nix` byte for byte
- [ ] `~/.ssh/id_ed25519` in the keyring
- [ ] `gh` `hosts.yml` in the keyring
- [ ] `*.local.md` in the keyring (they are gitignored; nothing else has them)
- [ ] `/home` copied, and **test-restored**: `cat` a file and open a photo
      *from the backup drive*, not from `/home`
- [ ] system-state tar written; libvirt qcow2 + NVRAM + swtpm copied
- [ ] BitLocker status inside the Windows guest known
- [ ] working tree clean, pushed, `nixos-rebuild build` green, hash recorded
- [ ] installer USB written and **booted once** to confirm the firmware takes it
- [ ] backup drive **unplugged** before you run a single `wipefs`

That last one is not paranoia. `wipefs -a` on the wrong `/dev/sd*` with the
backup attached ends this story badly, and the only defence that always works
is the drive not being there.

### Make the installer USB

Your flake tracks `nixos-unstable`, so take the unstable minimal ISO:

```
https://channels.nixos.org/nixos-unstable/latest-nixos-minimal-x86_64-linux.iso
```

If that path 404s, get the current link from <https://nixos.org/download/>.
(I could reach `channels.nixos.org` from this machine but the ISO fetch itself
timed out behind the VPN, so treat the URL as the documented pattern rather
than something I verified end to end.) A current *stable* minimal ISO works
equally well — `nixos-install --flake` builds from the flake's own nixpkgs, so
the ISO's channel has no bearing on what gets installed.

```bash
lsblk -d -o NAME,SIZE,MODEL,TRAN        # identify the stick. Twice.
sudo dd if=./nixos-minimal-*.iso of=/dev/sdX bs=4M status=progress conv=fsync
sync
```

`of=/dev/sdX`, the whole device, not a partition.

### Firmware and the wifi problem

In BIOS/UEFI setup: UEFI boot, **Secure Boot off** (nothing here uses
lanzaboote), and if a Windows "fast startup"/hibernation flag is set, it stops
mattering once `p3` is gone.

The installer will struggle with wifi. This laptop's Realtek RTL8852BE needs

```
options rtw89_pci disable_aspm_l1=y disable_clkreq=y
options rtw89_core disable_ps_mode=y
```

to stop `rtw89_hw_scan_offload -110` scan timeouts — that is
`boot.extraModprobeConfig` in the device file, and the ISO has none of it. So:

1. **Best — USB-tether the OnePlus 12.** Plug it in, enable USB tethering in
   Android settings, and the ISO brings up `usb0` with DHCP automatically. No
   drivers, no scan timeouts, and you already use this cable for `phone-mount`.
2. **Ethernet**, if you have a USB adapter.
3. Wifi as a last resort, on the minimal ISO:
   ```bash
   sudo systemctl start wpa_supplicant
   wpa_cli
   > add_network
   > set_network 0 ssid "YOUR_SSID"
   > set_network 0 psk "YOUR_PSK"
   > enable_network 0
   > quit
   ```
   Your PSKs are in the keyring under `system-connections/`.

Confirm before continuing: `ping -c3 cache.nixos.org`.

---

## 8. Partition and format

Boot the installer, `sudo -i`, and confirm the disk identity one more time —
with the backup drive unplugged there should be exactly one NVMe device:

```bash
lsblk -o NAME,SIZE,MODEL,FSTYPE,LABEL
# /dev/nvme0n1 must read 476.9G, WD PC SN740 SDDQMQD-512G-1201
```

Wipe signatures and the partition table:

```bash
wipefs -a /dev/nvme0n1
nix-shell -p gptfdisk --run 'sgdisk --zap-all /dev/nvme0n1'
```

`wipefs` clears filesystem magic; `sgdisk --zap-all` clears both the GPT and
the protective MBR, including the backup GPT at the end of the disk. Doing
only one of the two leaves remnants that confuse tooling later.

Partition:

```bash
parted /dev/nvme0n1 -- mklabel gpt
parted /dev/nvme0n1 -- mkpart ESP   fat32 1MiB 2GiB
parted /dev/nvme0n1 -- set 1 esp on
parted /dev/nvme0n1 -- mkpart nixos ext4  2GiB 100%
parted /dev/nvme0n1 -- print
```

2 GiB of ESP, not the 1 GiB you have now. systemd-boot copies a kernel and an
initrd into `/boot` **per generation**, `kernelPackages = linuxPackages_latest`
means a fat initrd with `enableAllFirmware`, and nothing in this config caps
the generation count. 75 MiB used of 1 GiB looks comfortable right up to the
day a rebuild dies with `No space left on device` on the ESP. 2 GiB costs
nothing out of 475. Also see [§16](#16-repo-changes-worth-making-afterwards)
about `configurationLimit`.

Format:

```bash
mkfs.fat -F 32 -n BOOT /dev/nvme0n1p1
mkfs.ext4 -m 1 -L nixos /dev/nvme0n1p2
```

`-m 1` is the reserved-blocks change from [§0](#one-ext4-tuning-choice-worth-making):
~4.7 GiB held back instead of ~24 GiB.

Mount:

```bash
mount /dev/disk/by-label/nixos /mnt
mkdir -p /mnt/boot
mount -o umask=0077 /dev/disk/by-label/BOOT /mnt/boot
findmnt /mnt /mnt/boot
```

---

## 9. Write `hardware-configuration.nix` by hand

Generate it for reference, then replace it. Do not just trust the generated
file — the header comment on the current one records it getting the root UUID
wrong on this exact machine:

```bash
nixos-generate-config --root /mnt --show-hardware-config
```

Write this instead:

```nix
# Hand-written, not generated. nixos-generate-config has recorded stale UUIDs
# on this machine before; by-label is stable across a reformat as long as the
# labels in REINSTALL.md are used, so this file does not need revisiting.
{ config, lib, pkgs, modulesPath, ... }:

{
  imports = [ (modulesPath + "/installer/scan/not-detected.nix") ];

  boot.initrd.availableKernelModules = [ "nvme" "xhci_pci" "usb_storage" "sd_mod" ];
  boot.initrd.kernelModules = [ ];
  boot.kernelModules = [ "kvm-amd" ];
  boot.extraModulePackages = [ ];

  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    fsType = "ext4";
  };

  fileSystems."/boot" = {
    device = "/dev/disk/by-label/BOOT";
    fsType = "vfat";
    options = [ "fmask=0077" "dmask=0077" ];
  };

  # No swap partition and no by-uuid swap entry, deliberately: a swapDevices
  # entry for a device that never appears makes systemd wait on the .device
  # unit and drop the boot to emergency mode. Swap is zram + /var/lib/swapfile,
  # both declared in ./default.nix.

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware.cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
}
```

**Why labels and not UUIDs.** A UUID is minted by `mkfs`, so it is wrong the
moment you reformat — which is the whole premise of this document. Labels you
choose survive. The tradeoff: `/dev/disk/by-label/nixos` is ambiguous if a
second attached filesystem carries the same label. That is not hypothetical
here — **`p2` and `p6` on the current disk are both labelled `root`**, which is
very likely how the stale-UUID confusion started. So: never label the backup
drive or a USB stick `nixos` or `BOOT`. The NixOS ISO labels its own root
`nixos-minimal-…`, so there is no clash with the installer.

Compare against the generated version before moving on. If
`availableKernelModules` gained entries, take them; if it lost `nvme`, stop and
work out why.

---

## 10. Restore the host keys — before installing

Order matters. `age.secrets.hermes-env` and `age.secrets.surfshark-key` are
both active in the device config, and agenix needs the host key present to
decrypt them. Put the keys in place first and the question never comes up:

```bash
mkdir -p /mnt/backup                      # replug the backup drive now
mount /dev/sdX1 /mnt/backup

install -d -m 0755 /mnt/etc/ssh
cp -a /mnt/backup/prometheus-keyring/ssh_host_* /mnt/etc/ssh/
chmod 0600 /mnt/etc/ssh/ssh_host_*_key
chmod 0644 /mnt/etc/ssh/ssh_host_*_key.pub
chown root:root /mnt/etc/ssh/ssh_host_*

cp -a /mnt/backup/prometheus-keyring/machine-id /mnt/etc/machine-id
```

Verify, out loud, that the key matches what the secrets expect:

```bash
cut -d' ' -f2 /mnt/etc/ssh/ssh_host_ed25519_key.pub
grep 'root@prometheus' /mnt/home/sid/nixos/secrets/secrets.nix
```

Identical `AAAA…` bodies, or stop and read
[§15](#15-if-the-host-key-is-gone-anyway).

---

## 11. Get the repo onto `/mnt`, then install

Restore it from the backup rather than cloning — the repo is private, so a
clone needs `gh auth login` first, and you have a known-good copy three feet
away:

```bash
mkdir -p /mnt/home/sid
cp -a /mnt/backup/home-sid/nixos /mnt/home/sid/nixos
cd /mnt/home/sid/nixos
git log --oneline -1          # must match the hash from §6
```

Now drop in the hardware config from [§9](#9-write-hardware-configurationnix-by-hand):

```bash
$EDITOR devices/laptop/prometheus/hardware-configuration.nix
```

### Install

```bash
nixos-install --root /mnt \
  --flake "path:/mnt/home/sid/nixos#prometheus" \
  --option extra-experimental-features 'nix-command flakes'
```

Two things in that command are load-bearing:

- **`--option extra-experimental-features`.** `workstation.baseline` is what
  turns flakes on for the *installed* system; the installer's own nix has not
  read your config yet and refuses `--flake` without this.
- **`path:` on the flake ref.** Without the prefix, nix treats
  `/mnt/home/sid/nixos` as a git tree and **only sees tracked files** — your
  brand-new `hardware-configuration.nix` would be invisible and the install
  would fail with a confusing evaluation error about a missing file. `path:`
  copies the directory as-is, untracked files included. The alternative is
  `git add -A` first, which as root also needs
  `git config --global --add safe.directory /mnt/home/sid/nixos` to get past
  git's dubious-ownership check. `path:` is fewer moving parts.

If you seeded a cache in [§5](#5-optional-seed-a-local-binary-cache), add
`--option extra-substituters "file:///mnt/backup/nix-cache" --option require-sigs false`.

`nixos-install` prompts for a **root** password at the end. Set one — you need
it to get a shell if `ly` ever refuses to log you in.

### Set `sid`'s password

Nothing in this repo declares one: there is no `hashedPassword`, no
`initialPassword`, and `users.mutableUsers` is left at its default of `true`.
`sid` lands with **no password**, which `ly` will not accept and `sudo` will
not either. This is the single most common way a NixOS reinstall ends at a
login prompt you cannot get past.

```bash
nixos-enter --root /mnt
passwd sid
exit
```

### Reboot

```bash
umount -R /mnt/boot /mnt/backup
umount -R /mnt
reboot
```

Pull the USB stick during POST.

---

## 12. Clear stale firmware boot entries

Windows, WinRE and Omarchy left entries in UEFI NVRAM pointing at partitions
that no longer exist. Harmless, but they clutter the boot menu:

```bash
nix-shell -p efibootmgr --run 'sudo efibootmgr -v'
# note the 4-hex-digit Boot numbers for Windows / omarchy / anything stale
nix-shell -p efibootmgr --run 'sudo efibootmgr -b 0003 -B'
```

One `-b … -B` per entry. Leave `Linux Boot Manager` (systemd-boot) alone.
`boot.loader.efi.canTouchEfiVariables = true` in `modules/baseline.nix` means
NixOS maintains its own entry.

---

## 13. Restore data

Log in as `sid` first so the home directory and HM activation exist, then:

```bash
DEST=/run/media/sid/BACKUP
```

### Home

```bash
rsync -aAXH --info=progress2 "$DEST/home-sid/" /home/sid/
```

Then the keyring bits that did not travel in the home copy:

```bash
install -m 0700 -d /home/sid/.ssh
install -m 0600 "$DEST/prometheus-keyring/sid-ssh/id_ed25519"  /home/sid/.ssh/
install -m 0644 "$DEST/prometheus-keyring/sid-ssh/id_ed25519.pub" /home/sid/.ssh/
install -m 0600 "$DEST/prometheus-keyring/sid-ssh/known_hosts" /home/sid/.ssh/

install -m 0700 -d /home/sid/.config/gh
install -m 0600 "$DEST/prometheus-keyring/gh/hosts.yml"  /home/sid/.config/gh/
install -m 0600 "$DEST/prometheus-keyring/gh/config.yml" /home/sid/.config/gh/

cp -a "$DEST/prometheus-keyring"/*.local.md \
      "$DEST/prometheus-keyring/REINSTALL.md" /home/sid/nixos/
```

`~/.ssh/config` is a Home Manager symlink into the store — do not restore a
real file over it; HM will just move it aside as `config.backup`.

### System state

```bash
sudo systemctl stop jellyfin tailscaled libvirtd
sudo tar -C / --numeric-owner -xpf "$DEST/prometheus-system-state.tar"
sudo systemctl start tailscaled jellyfin libvirtd
```

### The Windows guest

Restore **before** the first rebuild, or right after stopping libvirtd. The
module's activation script does `if [ ! -e <diskPath> ]; then qemu-img create`,
so it will not overwrite a qcow2 that is already there — but if it has already
created an empty one, you are overwriting that:

```bash
sudo systemctl stop libvirtd
sudo rsync -aAX -S --info=progress2 \
  "$DEST/libvirt/win11.qcow2" /var/lib/libvirt/images/
sudo install -d -m 0711 /var/lib/libvirt/qemu/nvram
sudo rsync -aAX "$DEST/libvirt/win11_VARS.fd" /var/lib/libvirt/qemu/nvram/
sudo install -d -m 0700 /var/lib/libvirt/swtpm
sudo rsync -aAX "$DEST/libvirt/swtpm-8f3d00e8/" \
  "/var/lib/libvirt/swtpm/8f3d00e8-e646-4215-8f59-a96f5e06f033/"
sudo chown -R root:root /var/lib/libvirt/images /var/lib/libvirt/qemu/nvram
sudo systemctl start libvirtd
sudo virsh -c qemu:///system start win11
```

---

## 14. First rebuild and verification

```bash
cd /home/sid/nixos
sudo nixos-rebuild switch --flake .#prometheus
```

A `switch` that survives is the proof that agenix decrypted — that is the
payoff from [§2](#2-the-keyring-the-one-step-that-makes-this-reinstall-different).
A `build`-only success proves nothing about secrets.

```bash
# Secrets actually decrypted
sudo ls -la /run/agenix/
# expect: hermes-env, surfshark-key, and anthropic-key if you rekeyed in §2

# Nothing broken
systemctl --failed
systemctl --user --failed

# Disk: this is the number the whole exercise was for
df -hT /
lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINT /dev/nvme0n1

# Swap: zram at priority 100, swapfile at 10
swapon --show
# zram0 ~5.8G and /var/lib/swapfile 16G

# Boot
bootctl status | head -20

# Flake hygiene: one nixpkgs, one home-manager
nix flake metadata

# Push path works -- this is a different mechanism from `gh auth status`
gh auth status
git push --dry-run

# Tailscale: same address as before, if you restored /var/lib/tailscale
tailscale status
tailscale ip -4

# Jellyfin, from the phone, on mobile data as well as wifi
systemctl status jellyfin
sudo iptables -S nixos-fw | grep -E '8096|7359|1900'
# expect 6 IPv4 accept rules across the three trustedSubnets

# Hardware video encode
nix-shell -p libva-utils --run vainfo | grep -i -E 'h264|hevc'

# The video library survived and is still in the layout Jellyfin parses.
# Check the real path, not /srv/media: the bind mount exists only inside
# jellyfin's own mount namespace, so /srv/media/videos reads as an empty
# directory from an ordinary shell even when everything is working.
ls ~/Videos/Shows | head
videos-tidy            # dry run: should propose nothing

# What jellyfin itself sees, from inside its namespace
sudo nsenter -t "$(systemctl show -p MainPID --value jellyfin)" -m \
  ls /srv/media/videos

# STT and the local model
systemctl --user status whisper-server
ollama list            # qwen2.5:3b, re-pulled declaratively (~2 GB)
```

### Things that need a human, not a rebuild

| Thing | Why | Action |
|---|---|---|
| Wifi | NM connections are in the keyring, not the config | restore `system-connections/`, or re-enter the PSK |
| Bluetooth | pairings are state | restored by the §13 tar; otherwise re-pair Woburn + Corne |
| `tailscale up` | node key is state | restored by the tar; otherwise `sudo tailscale up` |
| Jellyfin libraries | DB is state | restored by the tar; otherwise re-add `/srv/media/videos` |
| Steam games | `steamapps` deliberately skipped | re-download |
| Flatpaks | declarative in `modules/flatpak.nix` | automatic; `.var/app` data came from the home copy |
| Doom Emacs | compiled cache | `doomsync` (the zsh function), or let the restored `.config/emacs` serve |
| Printer | CUPS queue is state | re-add the HP over mDNS; avahi is already on |
| `ollama` model | declarative `loadModels` | automatic, ~2 GB |
| whisper model | `fetchurl` in `modules/stt.nix` | automatic, in the store |
| kanata layout | symlink created by activation | automatic |

---

## 15. If the host key is gone anyway

If the keyring is lost, or you decide not to restore it, the fresh install
cannot decrypt anything and `nixos-rebuild switch` fails during activation
while `build` still passes. Recovery:

1. Comment out **every** `age.secrets.*` block in
   `devices/laptop/prometheus/default.nix`, and set
   `workstation.surfshark.enable = false` and
   `workstation.backup.enable = false`. Now `switch` works.
2. Read the new key: `cat /etc/ssh/ssh_host_ed25519_key.pub`.
3. Update the `prometheus = "ssh-ed25519 …"` line in `secrets/secrets.nix` and
   the date comment above it.
4. **Rekey from karuppu**, which holds the `myUser` private key. A brand-new
   host cannot rekey itself — it is not yet a recipient of anything:
   ```bash
   # on karuppu
   cd ~/nixos && git pull && cd secrets && agenix --rekey
   git commit -am "rekey secrets for reinstalled prometheus" && git push
   ```
5. `git pull` on prometheus, uncomment the blocks, `switch`.

This is exactly the hole the 2026-10-09 reinstall fell into, and it is why
`anthropic-key` sat broken for five days. [§2](#2-the-keyring-the-one-step-that-makes-this-reinstall-different)
exists so you never run this section.

### If it will not boot at all

Boot the installer USB and chroot in:

```bash
mount /dev/disk/by-label/nixos /mnt
mount -o umask=0077 /dev/disk/by-label/BOOT /mnt/boot
nixos-enter --root /mnt
```

From there: `nixos-rebuild switch --flake path:/home/sid/nixos#prometheus`, or
pick an older generation at the systemd-boot menu. Note that on a *fresh*
install there is exactly one generation — the rollback safety net you are used
to does not exist until you have rebuilt a few times. That is another argument
for getting [§6](#6-freeze-the-config-and-the-lock) right.

---

## 16. Repo changes worth making afterwards

Once the machine is up and you have breathing room:

- **Cap the generations on the ESP.** 2 GiB is generous, not infinite:
  ```nix
  boot.loader.systemd-boot.configurationLimit = 10;
  ```
  in `modules/baseline.nix`. With `nix.gc` already deleting generations older
  than 7 days, keeping unbounded boot entries buys nothing.
- **Commit the new `hardware-configuration.nix`** with its by-label devices,
  and delete the stale-UUID warning from the header — it no longer applies.
- **Decide where this file and `BOOTSTRAP.local.md` live long term.** Both are
  currently untracked, which is why §2 hand-copies them to a USB stick: a
  bootstrap document that dies with the disk it describes is a single point of
  failure, and a USB stick is a weaker guarantee than a private git remote.
  Either track them, or add the copy step to a routine you actually run.
- **Reconsider `workstation.backup.enable`.** With `anthropic-key` rekeyed and
  475 GiB of root, the reason it was off ("blocked until the secrets are
  rekeyed") is gone, and `paths = [ "/home/sid/Downloads/Epubs" ]` is a very
  small slice of what you would actually miss. `~/Obsidian`, `~/org`,
  `~/finance`, `~/vimwiki` and `~/Dev-Projects` are ~5 GiB together and would
  have made this whole document shorter.
- **Revisit `services.logind` lid handling** if you still want it; it was
  deliberately left as `suspend` on 2026-10-14.
