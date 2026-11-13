# PUT NIXOS ON KARUPPU. CAVEMAN WAY.

KARUPPU = BIG BOX. AMD. FOR GAMES.
RIGHT NOW KARUPPU HAVE WINDOWS. WE KILL WINDOWS. ALL OF IT.

**MAIN WAY = CLICKY INSTALLER.** POINT, CLICK, DONE. THEN SWAP IN THIS CONFIG.
HAND-SMASH WAY (TYPE `sgdisk` YOURSELF) MOVED TO **APPENDIX A**. ONLY FOR
WHEN CLICKY INSTALLER REFUSE, OR CAVEMAN WANT BIG `/boot` FROM START.

READ WHOLE ROCK BEFORE SMASH. EVERYTHING BEFORE **§3** CAN UNDO.
NOTHING AFTER **§3** CAN UNDO.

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
| DESKTOP AFTER | NIRI + NOCTALIA + STYLIX TOKYO NIGHT. LOGIN = `ly` |
| GAMES | STEAM, LUTRIS, BOTTLES, GAMEMODE, MANGOHUD, GAMESCOPE, PROTONUP-QT |
| KEYBOARD | QWERTY FIRST BOOT (NOT COLEMAK — GAMES NEED WASD) |
| SWAP | ZRAM 25% + 16G FILE ON ROOT |
| SECRETS | NONE AT FIRST. ON PURPOSE. SEE §10 |
| HERMES / SURFSHARK | OFF AT FIRST. NO KEY YET. SEE §10 |

### THREE BIG ROCKS. REMEMBER THESE OR CRY LATER.

1. **NAME THE USER `sid` IN INSTALLER.** NOT `vks`. NOT `karuppu`. `sid`.
   THIS CONFIG DECLARE USER `sid` WITH **NO PASSWORD** (`modules/baseline.nix`).
   `users.mutableUsers` IS TRUE, SO PASSWORD YOU TYPE IN INSTALLER SURVIVES —
   BUT ONLY IF NAME MATCH. WRONG NAME = `ly` ASK FOR PASSWORD THAT NOT EXIST.
2. **FIRST REBUILD NEED EXTRA FLAG.** FLAKES NOT ON YET. SEE §7.
3. **MAKE `/boot` BIG (2G) OR CAP GENERATIONS.** CLICKY INSTALLER MAKE 512M ESP.
   TOO SMALL FOR THIS CONFIG. SEE §3.3 AND APPENDIX B.

---

## 1. CLUB AND STICK

DO ON PROMETHEUS. NEED USB STICK 4G OR BIGGER. STICK GET WIPED.

**GET THE *GRAPHICAL* ISO. NOT "GNOME" ISO — THAT NAME IS DEAD AND 404 NOW.**

```bash
cd ~/Downloads
curl -LO https://channels.nixos.org/nixos-26.05/latest-nixos-graphical-x86_64-linux.iso

# CHECK IT NOT BROKEN. COMPARE WITH SHA-256 LINK ON nixos.org/download
sha256sum latest-nixos-graphical-x86_64-linux.iso

# FIND STICK. LOOK FOR RIGHT SIZE. DO NOT GUESS.
lsblk -o NAME,SIZE,MODEL,TRAN

# BURN. CHANGE sdX TO YOUR STICK. NOT sda IF sda IS YOUR LAPTOP DISK.
sudo dd if=latest-nixos-graphical-x86_64-linux.iso of=/dev/sdX bs=4M status=progress oflag=sync
```

> LIVE SESSION ON THIS STICK IS **PLASMA 6**, NOT GNOME. DO NOT PANIC.
> INSTALLER (CALAMARES) STILL LET CAVEMAN *INSTALL* GNOME. §3.5.
> ALSO DOES NOT MATTER MUCH — §7 THROW THE WHOLE DESKTOP AWAY ANYWAY.

ALSO: GITHUB TOKEN ON PHONE OR IN PASSWORD BOX. NEEDED IN §5.
REPO IS **PRIVATE**. MAKE TOKEN AT `github.com/settings/tokens` → CLASSIC → SCOPE `repo`.
(OR JUST LOG INTO GITHUB IN BROWSER AND DOWNLOAD ZIP. ALSO FINE. §5.)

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

SAVE. REBOOT. PICK USB IN BOOT MENU. WAIT FOR PLASMA DESKTOP.

---

## 3. CLICKY INSTALL

DOUBLE-CLICK **"INSTALL NIXOS"** ON LIVE DESKTOP. CALAMARES WAKE UP.
CLICK THROUGH. HERE IS WHAT TO PICK ON EACH PAGE.

### 3.1 WELCOME / LOCATION / KEYBOARD

- LANGUAGE: ENGLISH. LOCATION: WHATEVER (CONFIG FORCE `Asia/Kolkata` LATER).
- KEYBOARD: **US QWERTY**. CONFIG ALSO SET QWERTY FIRST BOOT. MATCH IT.

### 3.2 NETWORK (DO IT NOW, NOT LATER)

CLICK WIFI ICON IN TRAY. PICK NET. TYPE PASSWORD.
**THIS IS WHY CLICKY WAY IS BETTER THAN HAND WAY** — NO `wpa_cli` GRUNTING.
CABLE STILL BEST IF CAVEMAN HAVE CABLE.

### 3.3 PARTITION — POINT OF NO RETURN

**AFTER THIS, WINDOWS IS DEAD. GAMES ON WINDOWS DEAD. SAVES DEAD.**
**SAVES YOU WANT = COPY OFF NOW. NOT AFTER.**

TWO CHOICES:

**EASY — "ERASE DISK":**
PICK IT. PICK THE RIGHT DISK (CHECK SIZE AND MODEL. NOT THE USB STICK).
SWAP: PICK "SWAP (WITH HIBERNATE)" OR "NO SWAP", EITHER FINE — CONFIG ADD ZRAM
AND A 16G SWAPFILE ANYWAY.
→ **BUT THIS GIVE 512M ESP. TOO SMALL.** MUST DO APPENDIX B AFTER. NOT OPTIONAL.

**BETTER — "MANUAL PARTITIONING":**
MORE CLICKS NOW, NO `/boot` PAIN LATER. MAKE EXACTLY TWO:

| # | SIZE | FS | MOUNT | FLAG |
|---|---|---|---|---|
| 1 | **2 GiB** | fat32 | `/boot` | `boot` / `esp` |
| 2 | REST | ext4 | `/` | — |

CAVEMAN PICK THIS ONE IF CAVEMAN PATIENT. 2G ESP = NEVER THINK ABOUT IT AGAIN.

### 3.4 USERS — **THE ROCK THAT BITE HARDEST**

- FULL NAME: WHATEVER.
- **LOGIN NAME: `sid`** ← TYPE EXACTLY THIS. NOT `vks`. NOT ANYTHING ELSE.
- PASSWORD: PICK GOOD ONE. **THIS BECOME CAVEMAN REAL PASSWORD** — IT SURVIVE
  §7 BECAUSE `users.mutableUsers` DEFAULT TRUE.
- "USE SAME PASSWORD FOR ADMIN": YES.
- AUTO-LOGIN: **OFF**.

WHY SO SERIOUS: `modules/baseline.nix` DECLARE `users.users.sid` AND SET **NO
PASSWORD AT ALL**. NO `hashedPassword`. NO `initialPassword`. SO:
- NAME IS `sid` → INSTALLER PASSWORD STAY. GOOD.
- NAME IS NOT `sid` → AFTER §7, `sid` EXIST WITH NO PASSWORD, `ly` DEFAULT TO
  `niri` SESSION, CAVEMAN LOCKED OUT. FIX NEED TTY (`Ctrl+Alt+F2`) AND
  `sudo passwd sid`. ANNOYING. JUST TYPE `sid`.

### 3.5 DESKTOP

PICK **GNOME**. (OR PLASMA. DOES NOT MATTER.)

WHY PICK ANY AT ALL IF §7 DELETE IT? BECAUSE CAVEMAN NEED **BROWSER** IN §5 TO
GET THE CONFIG, AND **WIFI CLICKY** TO GET WATER. SO PICK A DESKTOP.
**DO NOT PICK "NO DESKTOP"** — THEN NO BROWSER, AND CAVEMAN STUCK IN CONSOLE
DOING APPENDIX A ANYWAY.

### 3.6 INSTALL

HIT INSTALL. WAIT. ~10 MIN. GO POKE FIRE.
WHEN DONE → **REBOOT**. PULL STICK OUT WHILE IT REBOOT.

NOW KARUPPU BOOT INTO PLAIN GNOME. NOT FINISHED. KEEP GOING.

---

## 4. WATER (NETWORK)

LOG INTO GNOME AS `sid` WITH PASSWORD FROM §3.4.
CLICK TOP-RIGHT → WIFI → PICK NET → PASSWORD. OR PLUG CABLE.

CHECK:

```bash
ping -c3 cache.nixos.org
```

NO PING = STOP. FIX WATER. §7 DOWNLOAD MANY GIGABYTE.

---

## 5. STEAL CONFIG

TWO WAYS. ZIP IS WHAT CAVEMAN PLANNED. GIT IS BETTER. DO EITHER NOW, GIT LATER (§9).

### WAY A — BROWSER ZIP (EASY)

1. OPEN FIREFOX. GO `github.com/vksarchy/nixos`. LOG IN.
2. GREEN **CODE** BUTTON → **DOWNLOAD ZIP**.
3. THEN:

```bash
cd ~/Downloads
unzip nixos-master.zip      # UNPACK TO nixos-master/
mv nixos-master ~/nixos
ls ~/nixos/flake.nix        # MUST EXIST
```

> ZIP HAVE **NO `.git`**. THAT IS OK FOR BUILDING — NIX TAKE A PLAIN FOLDER
> FINE, IT JUST COPY EVERYTHING. BUT CAVEMAN CANNOT `git pull` OR `git push`.
> FIX IN §9 AFTER MACHINE WORK.

### WAY B — GIT CLONE (BETTER, NEED TOKEN)

```bash
nix-shell -p git            # git not installed yet on fresh GNOME system
git clone https://github.com/vksarchy/nixos.git ~/nixos
# USERNAME = vksarchy ; PASSWORD = THE TOKEN FROM §1
cd ~/nixos && ls devices/desktop/karuppu
```

MUST SHOW `default.nix` AND `hardware-configuration.nix`.

---

## 6. SWAP HARDWARE ROCK

INSTALLER ALREADY WROTE A GOOD HARDWARE FILE FOR THE REAL DISK. STEAL IT.
IT USE UUIDs, WHICH IS CORRECT HERE — INSTALLER KNOW THE REAL UUIDs.

```bash
# COPY INSTALLER'S OVER THE ONE IN THE REPO. WHOLE FILE. NOT JUST PART.
cp /etc/nixos/hardware-configuration.nix \
   ~/nixos/devices/desktop/karuppu/hardware-configuration.nix

# LOOK AT IT. SANITY CHECK.
cat ~/nixos/devices/desktop/karuppu/hardware-configuration.nix
```

MUST HAVE: `fileSystems."/"`, `fileSystems."/boot"`, `nixpkgs.hostPlatform`.

**PATHS CAVEMAN GET WRONG:**

| WRONG | RIGHT |
|---|---|
| `/mnt/nixos/hardware.config` | `/etc/nixos/hardware-configuration.nix` |
| `hosts/desktop/karupu/` | `devices/desktop/karuppu/` |
| `hardware.config` | `hardware-configuration.nix` |

`/mnt` ONLY EXIST DURING LIVE INSTALL. AFTER REBOOT IT IS `/etc/nixos`.
FOLDER IS **`devices`**, NOT `hosts`. **`karuppu` HAVE TWO `p`** — `flake.nix`
POINT AT `./devices/desktop/karuppu/default.nix`, SO TYPO = EVAL ERROR.

> IF INSTALLER MADE A SWAP PARTITION, THE COPIED FILE HAVE A `swapDevices`
> LINE. FINE. CONFIG ALSO ADD A 16G SWAPFILE. BOTH WORK TOGETHER — NIX MERGE
> THE LISTS. WANT ONLY ONE? DELETE THE `swapDevices` BLOCK IN
> `devices/desktop/karuppu/default.nix`.

---

## 7. BUILD HUT

**FLAKES NOT ON YET.** INSTALLER CONFIG DO NOT ENABLE THEM. THIS CONFIG DOES —
IN `modules/baseline.nix` — BUT THAT ONLY TURN ON *AFTER* FIRST SWITCH WORK.
EGG AND CHICKEN. SO FIRST TIME ONLY, PASS THE FLAG:

```bash
cd ~/nixos
sudo nixos-rebuild switch --flake .#karuppu \
  --option extra-experimental-features "nix-command flakes"
```

NOW WAIT LONG TIME. BIG CLOSURE. STEAM, EMACS, NIXVIM, FLATPAK, LIBVIRT.
GO EAT MAMMOTH. 30 MIN. MAYBE MORE ON SLOW WATER.

AFTER THIS ONE WORK, FLAG NEVER NEEDED AGAIN. JUST `re`.

**WHAT THIS DO TO GNOME:** KILL IT. `--flake` IGNORE `/etc/nixos/configuration.nix`
COMPLETELY. SO GNOME + GDM GONE, NIRI + `ly` TAKE OVER. THAT IS THE POINT.
BUT MEANS **NO DESKTOP TO FALL BACK ON** IF NIRI SULK. FALLBACK IS BOOT MENU (§12).

### HUT FALL DOWN?

| ROCK SAYS | CAVEMAN DO |
|---|---|
| `experimental Nix feature 'nix-command' is disabled` | FORGOT THE `--option` FLAG ABOVE |
| `path ... is not tracked by Git` | ONLY IF WAY B. `cd ~/nixos && git add -A` |
| `cannot find flake attribute ... karuppu` | FOLDER TYPO. `karuppu`, TWO `p`. `devices` NOT `hosts` |
| `does not specify your root file system` | §6 COPY FAILED. FILE EMPTY OR WRONG PATH |
| `error: hash mismatch` / NETWORK DIE | RUN SAME COMMAND AGAIN. IT RESUME |
| `assertion ... surfshark` OR `hermes` | SECRET THING TURNED ON TOO EARLY. §10 |
| `No space left on device` ON `/boot` | 512M ESP. APPENDIX B |
| OUT OF SPACE ON `/` | NEED ~40G FREE MINIMUM FOR THIS CLOSURE |

---

## 8. WAKE UP

```bash
sudo reboot
```

`ly` LOGIN SHOW UP (SMALL, TEXTY, NOT GNOME). LOG IN AS `sid`, PASSWORD FROM §3.4.
NIRI START. NOCTALIA BAR SHOW UP. TOKYO NIGHT COLORS.

CHECK CAVEMAN ON RIGHT MACHINE:

```bash
whereami     # SHOULD SAY karuppu
re           # = sudo nixos-rebuild switch --flake .#karuppu
nre          # = nh os switch .#karuppu
```

PASSWORD NOT WORK? NAME WAS NOT `sid` IN §3.4. FIX:
`Ctrl+Alt+F2` → LOG IN AS THE OTHER NAME → `sudo passwd sid` → `Ctrl+Alt+F1`.

---

## 9. MAKE IT REAL GIT (IF CAVEMAN USED ZIP)

ZIP HAVE NO `.git`, SO NO PULL, NO PUSH. FIX NOW:

```bash
nix-shell -p git     # or just `git`, it is in the config now
cd ~
mv nixos nixos-zip
git clone https://github.com/vksarchy/nixos.git ~/nixos
# USERNAME = vksarchy ; PASSWORD = TOKEN

# PUT THE REAL HARDWARE FILE BACK IN
cp nixos-zip/devices/desktop/karuppu/hardware-configuration.nix \
   nixos/devices/desktop/karuppu/hardware-configuration.nix

cd ~/nixos && git status        # SHOULD SHOW ONLY THAT ONE FILE CHANGED
re                             # PROVE IT STILL BUILD
rm -rf ~/nixos-zip
```

THEN COMMIT THE REAL HARDWARE FILE SO NEXT TIME IS FREE:

```bash
git add devices/desktop/karuppu/hardware-configuration.nix
git commit -m "karuppu: real hardware-configuration from the installer"
git push
```

---

## 10. SECRET ROCKS (DO LATER, NOT NOW)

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

## 11. GAME TIME

```bash
# CHECK AMD GPU AWAKE AND VULKAN ALIVE
vulkaninfo --summary | head -30
glxinfo -B | grep -i 'device\|opengl renderer'
radeontop                 # GPU GO BRRR

# STEAM. ALREADY INSTALLED BY modules/gaming.nix
steam

# PROTON-GE ALREADY THERE (proton-ge-bin). STEAM → GAME → PROPERTIES →
# COMPATIBILITY → PICK "GE-Proton". NEED NEWER THAN NIXPKGS? THEN:
protonup-qt

# GPU FAN / POWER LIMIT / UNDERVOLT. CLICKY. DAEMON ALREADY RUNNING.
lact

# NTSYNC LOADED? PROTON 10+ USE IT FOR FREE FPS
ls -l /dev/ntsync

# FPS NUMBERS ON SCREEN
mangohud steam            # OR SET LAUNCH OPTION: mangohud %command%
goverlay                  # CLICKY CONFIG FOR MANGOHUD

# GAMEMODE FOR ONE GAME — LAUNCH OPTION IN STEAM:
#   gamemoderun %command%
#   OR BOTH:  gamemoderun mangohud %command%
```

**BIG PICTURE ON TV / COUCH MODE:** AT `ly` LOGIN, PICK SESSION **Steam**
(NOT niri). GAMESCOPE + BIG PICTURE, LIKE STEAM DECK. EXIT STEAM = BACK TO `ly`.
(`home/steam.nix` HAVE OLD tty1 TRICK. IT NEVER FIRE — BASH HOOK, SHELL IS zsh.)

**KEYBOARD:** QWERTY NOW. WANT COLEMAK FOR TYPING?

```bash
kanata-layout colemak     # STICKS AFTER REBOOT
kanata-layout qwerty      # BACK FOR GAMES
kanata-layout             # LIST ALL
```

HATE KANATA ON GAME BOX? PUT `kanata.enable = false;` IN THE `workstation` BLOCK.

**MONITOR / REFRESH RATE:** KARUPPU USE SAME `config/niri/config.laptop.kdl`
AS THE LAPTOPS (`config.desktop.kdl` IS OLD, NOT USED). IT ALREADY HAVE
`DP-2` 1080p@144 AND `HDMI-A-1`. OTHER NAME? ADD `output` BLOCK THERE:

```bash
niri msg outputs          # SEE REAL NAMES AND MODES
vim config/niri/config.laptop.kdl
re
```

---

## 12. WHEN THINGS BREAK

| THING BROKE | CAVEMAN FIX |
|---|---|
| NO BOOT MENU AFTER INSTALL | SECURE BOOT BACK ON, OR BIOS BOOT ORDER MOVED. SEE §2 |
| BOOT GO TO `emergency mode` | ROOT NOT FOUND. BOOT ISO, CHECK `lsblk -f`, COMPARE UUID WITH `hardware-configuration.nix` |
| `ly` ASK PASSWORD, NOTHING WORK | USER NOT NAMED `sid` IN §3.4. `Ctrl+Alt+F2`, `sudo passwd sid` |
| BLACK SCREEN AFTER `ly` | `journalctl -b -u display-manager -e`. ALSO `lspci -k \| grep -A3 VGA` |
| `/boot` FULL | APPENDIX B |
| STEAM SAY MISSING 32-BIT | `hardware.graphics.enable32Bit` GOT TURNED OFF. PUT BACK |
| GAME DIES AND TAKE STEAM WITH IT | OOM KILLER. `journalctl -k \| grep -i 'out of memory'`. RAISE SWAPFILE IN `default.nix` |
| BUILD SAY `assertion failed` | READ THE WORDS. USUALLY SECRET THING ON WITHOUT KEY. §10 |

**GO BACK IN TIME — THIS IS THE REAL SAFETY NET:**

```bash
sudo nixos-rebuild switch --rollback    # no reboot
```

OR REBOOT AND PICK OLDER ENTRY IN `systemd-boot` MENU. THE GNOME GENERATION
FROM §3 IS STILL IN THERE UNTIL GARBAGE COLLECT EAT IT (7 DAYS, SEE `nix.gc`).

---

## 13. CAVEMAN CHECKLIST

- [ ] GRAPHICAL ISO BURNED (§1)
- [ ] TOKEN OR GITHUB LOGIN READY (§1)
- [ ] BIOS: UEFI ON, SECURE BOOT OFF, AHCI, REBAR ON (§2)
- [ ] SAVES COPIED OFF WINDOWS (§3.3)
- [ ] RIGHT DISK PICKED (§3.3)
- [ ] `/boot` IS 2G — OR APPENDIX B ON TODO LIST (§3.3)
- [ ] **USER NAMED `sid`** (§3.4)
- [ ] A DESKTOP PICKED, NOT "NO DESKTOP" (§3.5)
- [ ] REBOOTED, GNOME WORK, PING WORK (§4)
- [ ] CONFIG AT `~/nixos` (§5)
- [ ] HARDWARE FILE COPIED TO `devices/desktop/karuppu/` (§6)
- [ ] REBUILD WITH `--option` FLAG DONE (§7)
- [ ] NIRI + `ly` LOGIN WORK, `whereami` SAY karuppu (§8)
- [ ] REAL GIT CLONE, HARDWARE FILE COMMITTED (§9)
- [ ] STEAM RUN, VULKAN ALIVE (§11)
- [ ] LATER: SECRETS REKEYED, HERMES + SURFSHARK ON (§10)

UGH. GOOD. GO PLAY GAME.

---
---

# APPENDIX A — HAND-SMASH WAY

ONLY USE THIS IF: CLICKY INSTALLER REFUSE TO RUN, OR CAVEMAN WANT THE
LABEL-BASED HARDWARE FILE THAT IS ALREADY COMMITTED (SO NO §6 COPY AT ALL).

**BIG DIFFERENCE:** THIS WAY USE THE `hardware-configuration.nix` ALREADY IN
THE REPO. IT FIND DISK BY **LABEL**, NOT UUID. SO CAVEMAN MUST MAKE LABELS
EXACT: `BOOT` (BIG LETTERS) AND `nixos` (SMALL). GET THEM RIGHT AND NOTHING
NEEDS EDITING — THAT IS WHY THE FILE IS WRITTEN THAT WAY, AND WHY CI CAN
CHECK THIS HOST BEFORE THE DISK EXISTS.

TARGET:

| PART | SIZE | FS | LABEL | WHERE |
|---|---|---|---|---|
| `p1` | 2 GiB | vfat | `BOOT` | `/boot` |
| `p2` | REST | ext4 | `nixos` | `/` |

### A.1 BOOT MINIMAL ISO

```bash
curl -LO https://channels.nixos.org/nixos-unstable/latest-nixos-minimal-x86_64-linux.iso
sudo dd if=latest-nixos-minimal-x86_64-linux.iso of=/dev/sdX bs=4M status=progress oflag=sync
```

BOOT IT. GET `nixos@nixos` PROMPT. THEN `sudo -i` AND STAY ROOT.

### A.2 WATER, HARD WAY

```bash
ping -c3 cache.nixos.org          # CABLE? DONE.
```

NO CABLE:

```bash
ip link                            # FIND CARD, usually wlan0
systemctl start wpa_supplicant
wpa_cli
#   add_network
#   set_network 0 ssid "YOUR_WIFI_NAME"
#   set_network 0 psk "YOUR_WIFI_PASSWORD"
#   enable_network 0
#   quit
ping -c3 cache.nixos.org
```

### A.3 FIND DISK

```bash
lsblk -o NAME,SIZE,MODEL,TRAN,MOUNTPOINT
DISK=/dev/nvme0n1          # CHANGE THIS. CHECK TWICE.
lsblk $DISK                # IS THIS THE WINDOWS DISK? YES? GOOD.
```

> NVME → PARTITIONS ARE `${DISK}p1`, `${DISK}p2`.
> SATA (`/dev/sda`) → `${DISK}1`, `${DISK}2` — **NO `p`**.

### A.4 SMASH — POINT OF NO RETURN

```bash
wipefs -a $DISK
sgdisk --zap-all $DISK

sgdisk -n1:0:+2G   -t1:ef00 -c1:BOOT  $DISK   # ESP
sgdisk -n2:0:0     -t2:8300 -c2:nixos $DISK   # ROOT, REST

partprobe $DISK
sleep 2
lsblk $DISK
```

### A.5 FORMAT + MOUNT — LABELS EXACT

```bash
mkfs.fat -F32 -n BOOT  ${DISK}p1
mkfs.ext4 -L  nixos    ${DISK}p2

lsblk -o NAME,FSTYPE,LABEL $DISK     # MUST SAY BOOT AND nixos

mount /dev/disk/by-label/nixos /mnt
mkdir -p /mnt/boot
mount -o umask=0077 /dev/disk/by-label/BOOT /mnt/boot
findmnt /mnt /mnt/boot
```

### A.6 GET CONFIG

```bash
nix-shell -p git
mkdir -p /mnt/etc && cd /mnt/etc
git clone https://github.com/vksarchy/nixos.git     # USER vksarchy, PASS = TOKEN
cd /mnt/etc/nixos
ls devices/desktop/karuppu
```

NO TOKEN? CARRY BY TARBALL. **NEED SECOND STICK** — THE ISO STICK IS ISO9660
AND CANNOT BE WRITTEN TO.

```bash
# ON PROMETHEUS, SECOND STICK IN:
cd /home/sid && tar czf /tmp/nixos.tgz nixos
cp /tmp/nixos.tgz /run/media/sid/SECONDSTICK/ && sync
# ON KARUPPU:
lsblk -o NAME,SIZE,LABEL,FSTYPE
mkdir -p /mnt/etc /stick && mount /dev/sdX1 /stick
tar xzf /stick/nixos.tgz -C /mnt/etc
ls /mnt/etc/nixos/flake.nix
umount /stick
```

> TARBALL MUST CARRY `.git`. NIX ONLY SEE TRACKED FILES IN A GIT REPO — NO
> `.git` AND IT IS JUST A FOLDER (STILL WORK), BUT HALF A `.git` IS TROUBLE.

### A.7 CHECK HARDWARE ROCK (USUALLY NOTHING TO DO)

```bash
nixos-generate-config --show-hardware-config --no-filesystems
```

COMPARE `boot.initrd.availableKernelModules` WITH THE COMMITTED FILE. MISSING
SOMETHING WEIRD (HBA, RAID CARD)? ADD IT, THEN `git add -A`.

**DO NOT** PASTE THE GENERATED `fileSystems` BLOCK — IT USE UUID, COMMITTED
FILE USE LABEL. KEEP LABEL.

### A.8 INSTALL

```bash
nixos-install --flake /mnt/etc/nixos#karuppu
```

AT END IT ASK **ROOT PASSWORD**. SET ONE. REMEMBER IT.

THEN `reboot`. `sid` HAVE **NO PASSWORD** THIS WAY (NO INSTALLER ASKED FOR ONE),
SO FIRST GO `Ctrl+Alt+F2`, LOG IN AS `root`, AND:

```bash
passwd sid
exit
```

THEN `Ctrl+Alt+F1` AND LOG IN AS `sid`. CONTINUE AT **§8**.

ALSO COPY CONFIG SOMEWHERE WRITABLE:

```bash
sudo cp -r /etc/nixos /home/sid/nixos
sudo chown -R sid:users /home/sid/nixos
```

---

# APPENDIX B — `/boot` GET FULL

ONLY NEEDED IF CAVEMAN LET CLICKY INSTALLER MAKE A **512M ESP** (§3.3 EASY WAY).

WHY IT HAPPEN: `modules/baseline.nix` USE `systemd-boot` AND
`linuxPackages_latest`. EVERY GENERATION PUT ITS OWN KERNEL + INITRD ON THE
ESP. THAT IS ~100M EACH. 512M HOLD MAYBE FOUR. THEN REBUILD DIE WITH
`No space left on device`.

**FIX — CAP THE GENERATIONS.** PUT THIS IN `modules/baseline.nix` NEXT TO
`systemd-boot.enable`:

```nix
boot.loader.systemd-boot.configurationLimit = 10;
```

OR, TO KEEP IT KARUPPU-ONLY, PUT IT IN `devices/desktop/karuppu/default.nix`
INSIDE `config = { ... }`.

THEN `re`. OLD ENTRIES GET CLEANED OUT.

**ALREADY FULL AND REBUILD WILL NOT RUN?** MAKE ROOM FIRST:

```bash
sudo nix-collect-garbage -d        # drop old generations
sudo /run/current-system/bin/switch-to-configuration boot   # rewrite /boot
df -h /boot
```

STILL STUCK? LIST WHAT IS THERE AND DELETE OLD KERNELS BY HAND:

```bash
ls -la /boot/EFI/nixos/
sudo bootctl list
```

**REAL FIX IS 2G ESP.** THAT MEAN REPARTITION, WHICH MEAN REINSTALL. SO IF
CAVEMAN STILL AT §3, GO BACK AND PICK MANUAL PARTITIONING. ONE MINUTE OF
CLICKING NOW, NO APPENDIX B EVER.
