# Installing potato (MacBook Pro, early 2015)

No separate NixOS install first: disko partitions the disk and `nixos-install`
installs this flake directly. **This erases the whole internal SSD, macOS
included.**

## Before you start (on tomato)

1. Write the NixOS **minimal** or graphical unstable/26.05 ISO to a USB stick.
2. Copy this repo, `.git` included, to a second stick (or push it and clone it
   in the installer). Flakes ignore untracked files, so the potato files must
   be at least `git add`ed.

## On the MacBook

1. Hold **Option (⌥)** at power-on and pick the EFI USB entry.
2. Connect Wi-Fi: `nmtui` (run `sudo systemctl start NetworkManager` first if
   it is not running).
3. Get the repo, for example into `~/nixos`.
4. Find the internal disk: `lsblk -o NAME,SIZE,MODEL,TRAN`. If the Apple SSD is
   not `/dev/sda`, edit `devices/laptop/potato/disko.nix`.
5. Install:

   ```sh
   cd ~/nixos
   sudo nix --experimental-features "nix-command flakes" \
     run github:nix-community/disko/latest -- \
     --mode destroy,format,mount --flake .#potato
   sudo nixos-install --flake .#potato --no-root-passwd
   sudo nixos-enter --root /mnt -c 'passwd sid'
   sudo cp -r ~/nixos /mnt/home/sid/nixos
   sudo nixos-enter --root /mnt -c 'chown -R sid:users /home/sid/nixos'
   sudo reboot
   ```

## After the first boot

- Wi-Fi: `nmtui`
- Rebuild: `nre`
- Keys: `Super+Return` terminal, `Super+D` launcher, `Super+W` browser,
  `Super+Shift+/` all bindings.
- The keyboard starts in Colemak. For QWERTY: `sudo kanata-switch qwerty`.

## If Wi-Fi misbehaves

The chip is a BCM43602, driven by the in-kernel `brcmfmac`.

- WPA handshake fails: add
  `boot.kernelParams = [ "brcmfmac.feature_disable=0x82000" ];` to
  `devices/laptop/potato/default.nix`.
- Weak signal or missing 5 GHz networks: set the country with
  `boot.extraModprobeConfig = "options cfg80211 ieee80211_regdom=IN";`.
- No interface at all: check the chip with `lspci -nn | grep -i network`.
