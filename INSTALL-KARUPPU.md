# PUT NIXOS ON KARUPPU. CAVEMAN WAY.

KARUPPU = BIG BOX. AMD. FOR GAMES.
RIGHT NOW KARUPPU HAVE WINDOWS. WE KILL WINDOWS. ALL OF IT.

READ WHOLE ROCK BEFORE SMASH. EVERYTHING BEFORE **§6** CAN UNDO.
NOTHING AFTER **§6** CAN UNDO.

> THIS ROCK TRACKED IN GIT. SO YOU READ IT ON PHONE. ON GITHUB.
> `github.com/vksarchy/nixos` → `INSTALL-KARUPPU.md`.
> NO PASSWORD WRITTEN HERE. ONLY PUBLIC THINGS.

---

## 0. WHAT CAVEMAN GET

| THING | WHAT |
|---|---|
| FLAKE NAME | `.#karuppu` |
| CONFIG LIVES | `devices/desktop/karuppu/` |
| GPU | AMD. MESA. RADV VULKAN. 32-BIT ON (STEAM NEED) |
| DISK | WHOLE DISK. NO WINDOWS. NO DUAL BOOT |
| DESKTOP | NIRI + NOCTALIA + STYLIX TOKYO NIGHT. LOGIN = `ly` |
| GAMES | STEAM, LUTRIS, BOTTLES, GAMEMODE, MANGOHUD, GAMESCOPE, PROTONUP-QT |
| KEYBOARD | QWERTY FIRST BOOT (NOT COLEMAK — GAMES NEED WASD) |
| SWAP | ZRAM 25% + 16G FILE ON ROOT |
| SECRETS | NONE AT FIRST. ON PURPOSE. SEE §11 |
| HERMES / SURFSHARK | OFF AT FIRST. NO KEY YET. SEE §11 |

DISK WILL LOOK LIKE THIS WHEN DONE:

| PART | SIZE | FS | LABEL | WHERE |
|---|---|---|---|---|
| `p1` | 2 GiB | vfat | `BOOT` | `/boot` |
| `p2` | REST | ext4 | `nixos` | `/` |

**LABELS MATTER.** `devices/desktop/karuppu/hardware-configuration.nix` LOOK FOR
`BOOT` AND `nixos` BY LABEL. SPELL EXACT. BIG LETTERS ON `BOOT`, SMALL ON `nixos`.
GET LABEL RIGHT = NO NEED TO MAKE NEW HARDWARE FILE.

---

## 1. CLUB AND STICK

DO ON PROMETHEUS. NEED USB STICK 2G OR BIGGER. STICK GET WIPED.

```bash
# GET MINIMAL ISO
cd ~/Downloads
curl -LO https://channels.nixos.org/nixos-unstable/latest-nixos-minimal-x86_64-linux.iso

# FIND STICK. LOOK FOR RIGHT SIZE. DO NOT GUESS.
lsblk -o NAME,SIZE,MODEL,TRAN

# BURN. CHANGE sdX TO YOUR STICK. NOT sda IF sda IS YOUR LAPTOP DISK.
sudo dd if=latest-nixos-minimal-x86_64-linux.iso of=/dev/sdX bs=4M status=progress oflag=sync
```

ALSO PUT GITHUB TOKEN ON STICK OR ON PHONE. YOU NEED IT IN §8.
REPO IS **PRIVATE**. NO TOKEN = NO CONFIG = NO INSTALL.
MAKE TOKEN AT `github.com/settings/tokens` → CLASSIC → SCOPE `repo`.

---

## 2. BIOS POKE

PUT STICK IN KARUPPU. TURN ON. MASH `DEL` OR `F2` OR `F11`.

MAKE BIOS DO THIS:

- **UEFI ON. CSM / LEGACY OFF.** NIXOS HERE IS UEFI ONLY (`systemd-boot`).
- **SECURE BOOT OFF.** NO LANZABOOTE IN THIS CONFIG. SECURE BOOT ON = NO BOOT.
- **FAST BOOT OFF.**
- **SATA MODE = AHCI.** NOT RAID. NOT IDE. RAID MODE = INSTALLER SEE NO DISK.
- **ABOVE 4G DECODING ON. RESIZABLE BAR ON.** AMD GPU LIKE THIS. MORE FPS.
- **XMP / EXPO ON.** RAM RUN FULL SPEED. FREE FPS.
- BOOT ORDER → USB FIRST.

SAVE. REBOOT.

---

## 3. BOOT ROCK

PICK USB IN BOOT MENU. WAIT. YOU GET `nixos@nixos` SHELL PROMPT.

CAVEMAN NOW ROOT:

```bash
sudo -i
```

STAY ROOT UNTIL §10.

---

## 4. WATER (NETWORK)

**CABLE IS BEST. PLUG CABLE. DONE.** CHECK:

```bash
ping -c3 cache.nixos.org
```

NO CABLE? THEN WIFI. MINIMAL ISO HAVE NO NETWORKMANAGER:

```bash
# FIND CARD NAME
ip link                      # usually wlan0 or wlp*

systemctl start wpa_supplicant
wpa_cli
# INSIDE wpa_cli, TYPE THESE ONE BY ONE:
#   add_network
#   set_network 0 ssid "YOUR_WIFI_NAME"
#   set_network 0 psk "YOUR_WIFI_PASSWORD"
#   enable_network 0
#   quit

ping -c3 cache.nixos.org
```

NO PING = STOP. FIX WATER FIRST. INSTALL NEED INTERNET FOR WHOLE DOWNLOAD.

---

## 5. FIND DISK

```bash
lsblk -o NAME,SIZE,MODEL,TRAN,MOUNTPOINT
```

LOOK AT LIST. FIND BIG ONE. NVME USUALLY `/dev/nvme0n1`. SATA USUALLY `/dev/sda`.
**UNPLUG USB STICK CONFUSION:** STICK ALSO IN LIST. STICK IS SMALL ONE. DO NOT SMASH STICK.

WRITE DISK NAME ON CAVE WALL. CAVEMAN CALL IT `$DISK` NOW:

```bash
DISK=/dev/nvme0n1          # CHANGE THIS. CHECK TWICE.
echo $DISK
lsblk $DISK                # LOOK. IS THIS THE WINDOWS DISK? YES? GOOD.
```

> IF NVME, PARTITIONS ARE `${DISK}p1`, `${DISK}p2`.
> IF SATA (`/dev/sda`), PARTITIONS ARE `${DISK}1`, `${DISK}2` — **NO `p`**.
> CAVEMAN USE RIGHT ONE BELOW.

---

## 6. SMASH DISK — POINT OF NO RETURN

**AFTER THIS, WINDOWS IS DEAD. GAMES ON WINDOWS DEAD. SAVES DEAD.**
**SAVES YOU WANT = COPY OFF NOW. NOT AFTER.**

BREATHE. THEN SMASH:

```bash
# KILL OLD TABLE AND OLD SIGNATURES
wipefs -a $DISK
sgdisk --zap-all $DISK

# MAKE TWO CAVES
sgdisk -n1:0:+2G   -t1:ef00 -c1:BOOT  $DISK   # ESP
sgdisk -n2:0:0     -t2:8300 -c2:nixos $DISK   # ROOT, REST OF DISK

# TELL KERNEL TO LOOK AGAIN
partprobe $DISK
sleep 2
lsblk $DISK
```

SEE TWO PARTITIONS? 2G AND BIG? GOOD. GO ON.

---

## 7. MAKE FIRE (FORMAT + MOUNT)

LABELS HERE. EXACT. `BOOT` BIG. `nixos` SMALL.

```bash
# NVME NAMES. IF SATA, DROP THE p.
mkfs.fat -F32 -n BOOT  ${DISK}p1
mkfs.ext4 -L  nixos    ${DISK}p2

# CHECK LABELS STUCK
lsblk -o NAME,FSTYPE,LABEL $DISK
```

MUST SAY `BOOT` AND `nixos`. IF NOT, DO AGAIN. CONFIG FIND DISK BY LABEL ONLY.

MOUNT:

```bash
mount /dev/disk/by-label/nixos /mnt
mkdir -p /mnt/boot
mount -o umask=0077 /dev/disk/by-label/BOOT /mnt/boot

findmnt /mnt /mnt/boot
```

---

## 8. STEAL CONFIG

GET GIT. REPO IS PRIVATE SO NEED TOKEN.

```bash
nix-shell -p git

mkdir -p /mnt/etc
cd /mnt/etc
# TYPE TOKEN WHEN IT ASK FOR PASSWORD. USERNAME = vksarchy
git clone https://github.com/vksarchy/nixos.git
cd /mnt/etc/nixos
ls devices/desktop/karuppu          # MUST SHOW default.nix + hardware-configuration.nix
```

NO TOKEN? NO INTERNET TO GITHUB? THEN CARRY CONFIG BY HAND FROM PROMETHEUS.
**NEED SECOND STICK.** THE ISO STICK FROM §1 IS BURNED WITH `dd` — IT IS
ISO9660 AND CAVEMAN CANNOT WRITE TO IT.

```bash
# ON PROMETHEUS — SECOND STICK PLUGGED IN:
cd /home/sid && tar czf /tmp/nixos.tgz nixos
cp /tmp/nixos.tgz /run/media/sid/SECONDSTICK/     # CHECK REAL PATH WITH lsblk
sync
```

```bash
# ON KARUPPU — BOTH STICKS IN, ISO SHELL, STILL ROOT:
lsblk -o NAME,SIZE,LABEL,FSTYPE                   # FIND SECOND STICK PARTITION
mkdir -p /mnt/etc /stick
mount /dev/sdX1 /stick                            # CHANGE sdX1
tar xzf /stick/nixos.tgz -C /mnt/etc              # UNPACKS TO /mnt/etc/nixos
ls /mnt/etc/nixos/flake.nix                       # MUST EXIST
umount /stick
```

> TARBALL CARRY `.git` TOO, SO NIX SEE THE FILES. IF CAVEMAN COPY WITHOUT
> `.git`, NIX SAY "not a flake" OR IGNORE EVERYTHING. KEEP `.git`.

### CHECK HARDWARE ROCK

CONFIG ALREADY HAVE HARDWARE FILE. BY LABEL. SO USUALLY FINE.
BUT LOOK IF KARUPPU NEED EXTRA MODULE:

```bash
nixos-generate-config --show-hardware-config --no-filesystems
```

COMPARE `boot.initrd.availableKernelModules` WITH THE ONE IN
`devices/desktop/karuppu/hardware-configuration.nix`.
SOMETHING MISSING (WEIRD SATA CARD, RAID THING)? ADD IT:

```bash
vim devices/desktop/karuppu/hardware-configuration.nix
git add -A      # NIX IGNORE FILES NOT IN GIT. MUST ADD.
```

**DO NOT** PASTE THE GENERATED `fileSystems` BLOCK IN. IT USE UUID. OUR FILE USE LABEL. LABEL IS BETTER.

---

## 9. BUILD HUT

```bash
nixos-install --flake /mnt/etc/nixos#karuppu
```

NOW WAIT LONG TIME. BIG CLOSURE. STEAM, EMACS, NIXVIM, FLATPAK, LIBVIRT.
GO EAT MAMMOTH. 30 MIN. MAYBE MORE ON SLOW WATER.

AT END IT ASK FOR **ROOT PASSWORD**. TYPE ONE. REMEMBER IT.

### HUT FALL DOWN?

| ROCK SAYS | CAVEMAN DO |
|---|---|
| `path ... is not tracked by Git` | `cd /mnt/etc/nixos && git add -A` |
| `does not specify your root file system` | LABEL WRONG. GO BACK §7 |
| `error: hash mismatch` / NETWORK DIE | RUN SAME COMMAND AGAIN. IT RESUME |
| `assertion ... surfshark` OR `hermes` | YOU TURNED SECRET THING ON TOO EARLY. §11 |
| OUT OF SPACE IN `/mnt` | DISK TOO SMALL FOR THIS CONFIG. NEED ~40G FREE MINIMUM |

---

## 10. WAKE UP

```bash
reboot
```

PULL STICK OUT WHILE IT REBOOT.

`ly` LOGIN SHOW UP. LOG IN AS `sid`.
**BUT `sid` HAVE NO PASSWORD YET.** SO FIRST GO TO TEXT CONSOLE: `Ctrl+Alt+F2`.
LOG IN AS `root` WITH PASSWORD FROM §9. THEN:

```bash
passwd sid
exit
```

BACK TO `Ctrl+Alt+F1`. LOG IN AS `sid`. NIRI START. NOCTALIA BAR SHOW UP.

NOW MOVE CONFIG TO HOME SO CAVEMAN CAN WORK ON IT:

```bash
sudo cp -r /etc/nixos /home/sid/nixos
sudo chown -R sid:users /home/sid/nixos
cd /home/sid/nixos
git remote -v        # SHOULD SAY vksarchy/nixos
```

TEST THE REBUILD WORDS (ALIASES FROM `home/zsh.nix`):

```bash
re        # = sudo nixos-rebuild switch --flake .#karuppu
nre       # = nh os switch .#karuppu
whereami  # SHOULD SAY karuppu
```

---

## 11. SECRET ROCKS (DO LATER, NOT NOW)

KARUPPU CANNOT READ SECRETS YET. THAT IS WHY HERMES AND SURFSHARK ARE **OFF**.
NEW MACHINE = NEW HOST KEY. OLD SECRETS NOT ENCRYPTED TO IT.
**TURNING THEM ON BEFORE THIS = BUILD FAIL.** (MODULES HAVE ASSERTIONS. GOOD.)

DO THIS WHEN CAVEMAN WANT VPN AND AI:

```bash
# 1. ON KARUPPU — GET THE NEW HOST KEY
cat /etc/ssh/ssh_host_ed25519_key.pub
```

```bash
# 2. ON PROMETHEUS — IT CAN STILL DECRYPT. EDIT WHITELIST.
cd ~/nixos/secrets
vim secrets.nix
#   ADD:  karuppu = "ssh-ed25519 AAAA... root@karuppu";
#   PUT   karuppu  INTO THE allHosts LIST

# 3. RE-ENCRYPT EVERYTHING TO BOTH MACHINES
agenix --rekey

# 4. ALL .age FILES CHANGED. COMMIT AND PUSH.
cd ~/nixos && git add -A && git commit -m "secrets: add karuppu as a recipient" && git push
```

```bash
# 5. BACK ON KARUPPU — PULL, THEN TURN THINGS ON
cd ~/nixos && git pull
```

NOW EDIT `devices/desktop/karuppu/default.nix`:

- DROP `hermes.enable = false;` AND ADD `environmentFiles = [ config.age.secrets.hermes-env.path ];`
- ADD BACK THE `surfshark` BLOCK AND THE `age.secrets` BLOCK
- OLD KARUPPU ALREADY HAD THESE. STEAL FROM GHOST:

```bash
git show e7a88bb~1:devices/desktop/karuppu/default.nix
```

- FILE TOP NEED `config,` IN THE ARGUMENTS AGAIN (IT USE `config.age.secrets`)

THEN `re`.

---

## 12. GAME TIME

```bash
# CHECK AMD GPU AWAKE AND VULKAN ALIVE
vulkaninfo --summary | head -30
glxinfo -B | grep -i 'device\|opengl renderer'
radeontop                 # GPU GO BRRR

# STEAM. ALREADY INSTALLED BY modules/gaming.nix
steam

# PROTON-GE (NEWER THAN NIXPKGS)
protonup-qt

# FPS NUMBERS ON SCREEN
mangohud steam            # OR SET LAUNCH OPTION: mangohud %command%
goverlay                  # CLICKY CONFIG FOR MANGOHUD

# GAMEMODE FOR ONE GAME — LAUNCH OPTION IN STEAM:
#   gamemoderun %command%
#   OR BOTH:  gamemoderun mangohud %command%
```

**BIG PICTURE ON TV / COUCH MODE:** `home/steam.nix` ALREADY DO THIS.
LOG IN ON `tty1` AND IT EXEC GAMESCOPE + STEAM TENFOOT AT 1920x1080.
WANT OTHER SIZE? EDIT `-W 1920 -H 1080` IN `home/steam.nix`.

**KEYBOARD:** QWERTY NOW. WANT COLEMAK FOR TYPING?

```bash
kanata-layout colemak     # STICKS AFTER REBOOT
kanata-layout qwerty      # BACK FOR GAMES
kanata-layout             # LIST ALL
```

HATE KANATA ON GAME BOX? PUT `kanata.enable = false;` IN THE `workstation` BLOCK.

**MONITOR / REFRESH RATE:** DESKTOP USE `config/niri/config.desktop.kdl`
(AUTOMATIC — `home/niri.nix` GIVE LAPTOP FILE ONLY TO PROMETHEUS).
FIX OUTPUT NAME AND Hz IN THERE:

```bash
niri msg outputs          # SEE REAL NAMES AND MODES
vim config/niri/config.desktop.kdl
re
```

---

## 13. WHEN THINGS BREAK

| THING BROKE | CAVEMAN FIX |
|---|---|
| NO BOOT MENU AFTER INSTALL | SECURE BOOT BACK ON, OR BIOS BOOT ORDER MOVED. SEE §2 |
| BOOT GO TO `emergency mode` | ROOT NOT FOUND. BOOT ISO, CHECK `lsblk -o NAME,LABEL`. LABEL MUST BE `nixos` |
| BLACK SCREEN AFTER `ly` | `journalctl -b -u display-manager -e`. ALSO CHECK AMD GPU IN `lspci -k \| grep -A3 VGA` |
| STEAM SAY MISSING 32-BIT | `hardware.graphics.enable32Bit` GOT TURNED OFF. PUT BACK |
| GAME DIES AND TAKE STEAM WITH IT | OOM KILLER. `journalctl -k \| grep -i 'out of memory'`. RAISE SWAPFILE SIZE IN `default.nix` |
| BUILD SAY `assertion failed` | READ THE WORDS. USUALLY SECRET THING ON WITHOUT KEY. §11 |
| WANT OLD GENERATION BACK | REBOOT, PICK OLDER ENTRY IN `systemd-boot` MENU |
| NIX DISK FULL | `sudo nix-collect-garbage -d` THEN `re` |

ROLL BACK WITHOUT REBOOT:

```bash
sudo nixos-rebuild switch --rollback
```

---

## 14. CAVEMAN CHECKLIST

- [ ] STICK BURNED (§1)
- [ ] TOKEN IN POCKET (§1)
- [ ] BIOS: UEFI ON, SECURE BOOT OFF, AHCI, REBAR ON (§2)
- [ ] PING WORK (§4)
- [ ] RIGHT DISK PICKED, SAVES COPIED OFF (§5)
- [ ] DISK SMASHED (§6)
- [ ] LABELS SAY `BOOT` AND `nixos` (§7)
- [ ] CONFIG AT `/mnt/etc/nixos` (§8)
- [ ] `nixos-install` DONE, ROOT PASSWORD SET (§9)
- [ ] `passwd sid`, NIRI LOGIN WORK, `whereami` SAY karuppu (§10)
- [ ] STEAM RUN, VULKAN ALIVE (§12)
- [ ] LATER: SECRETS REKEYED, HERMES + SURFSHARK ON (§11)

UGH. GOOD. GO PLAY GAME.
