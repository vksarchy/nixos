# Module tweaks: prometheus + potato

**Scope:** `nixosConfigurations.prometheus` and `nixosConfigurations.potato`, all `modules/*.nix`
both hosts import through `modules/profiles/workstation.nix`, the two device files, and the HM
files each host imports. Branch `potato`, working tree as of 2026-10-31 (dirty: `home/minimal.nix`,
`home/zsh.nix` and the staged potato/howcopy changes are included).

**Method:** read every module end to end. Ran `nix eval` against both hosts for `config.warnings`,
`environment.systemPackages` vs `home-manager.users.sid.home.packages` (duplicates),
`users.groups`, `nixpkgs.config.permittedInsecurePackages`, and the `.description` of every
upstream option named below. Nothing was edited, built or switched.

**Earlier docs checked first:** `nixos-audit.md` (2026-10-12) and `trynix.md`. Items the git log
shows as fixed since then (flatpak rename, swayidle attrset, ssh `matchBlocks`→`settings`,
`pkgs.system`, the `/bin` sweep in 3ce7e5b, hermes/surfshark/backup assertions, `audio`/`sound`
groups) are not repeated. A few audit items are **still unfixed** and come back here because they
are good pattern exercises; they are marked *(carried from nixos-audit.md)*.

> Note: `flake.nix` still defines `karuppu` (re-added in ac8f327), although the brief says it is
> gone. It is out of scope here and was not evaluated.

---

## Summary

| # | Module file | Finding | Pattern | Difficulty | Behavior change? |
|---|---|---|---|---|---|
| 1 | `modules/tmux.nix` | `accent` / `accentSecondary` options are declared but never read | P1 | easy | no |
| 2 | `polkit.nix`, `virtualization.nix`, `books.nix`, `office.nix`, `comms.nix` | `mkEnableOption` text reads "Whether to enable Enable polkit." etc. | P1 | easy | no |
| 3 | `home/ssh.nix` | HM `programs.ssh` default-config warning, on **both** hosts *(carried)* | P6 | easy | no |
| 4 | `modules/ssh.nix` | Port 22 opened by hand; `services.openssh.openFirewall` already does it *(carried)* | P6 | easy | no |
| 5 | `modules/localsend.nix` | Hand-rolled package + ports; `programs.localsend` exists | P6 | easy | no |
| 6 | `clipboard.nix`, `stt.nix`, `kanata/kanata.nix` | 6 hand-built `${pkg}/bin/x` paths left after the getExe sweep | P6 | easy | no |
| 7 | `modules/kanata/kanata.nix` | Four hand-written `environment.etc` lines duplicate `layoutNames` | P4 | easy | no |
| 8 | `devices/laptop/prometheus/default.nix` | `micmute-led-off` is a whole service for one sysfs write | P6 | easy | no (unverified timing) |
| 9 | `modules/packages.nix` | ventoy's insecure exemption is global, so potato carries it without ventoy | P3 | easy | no |
| 10 | `modules/polkit.nix` | kanata's polkit rules live in polkit.nix; fprint rule is dead *(part carried)* | P3 | easy | no |
| 11 | `modules/baseline.nix` | `libvirtd`, `borg`, duplicate `input` in `extraGroups`; potato has no `libvirtd` group | P3 | easy | no |
| 12 | `baseline.nix` ↔ potato device | potato needs 3× `lib.mkForce` because baseline sets plain values | P2 | easy | no |
| 13 | `profiles/workstation.nix`, `comms.nix`, `media.nix`, both devices | Profile overrides module defaults; potato restates profile defaults | P1 | easy | no |
| 14 | `packages.nix`, `kanata.nix`, `niri.nix`, HM | Same package installed twice (Vial, feh, swayidle, starship, direnv, oh-my-zsh, git, ripgrep, shellcheck) | P2 | easy | no |
| 15 | `stt.nix`, `clipboard.nix` | Script helpers put on PATH although the scripts use store paths | P2 | easy | **yes** |
| 16 | `modules/jellyfin.nix` | `hardwareDecodingCodecs` is 10 bools; potato spells out all 10 | P1 | medium | no |
| 17 | both device files | Lid-switch policy copy-pasted; differs in one value | P1 | medium | no |
| 18 | both device files | zram + swappiness/page-cluster block copy-pasted | P2 | medium | no |
| 19 | `packages.nix`, potato device | safeeyes / blueman / appimage-run / gamescope installed as bare packages; upstream `enable`s exist | P6 | medium | **yes** |
| 20 | `stt.nix` ↔ prometheus device | `stt.cleanup` needs Ollama but doesn't own it; Ollama runs with cleanup off | P7 | medium | **yes** (prometheus) |
| 21 | `modules/gaming.nix` | Steam sub-options set when `steam = false`; graphics/vulkan duplicated *(part carried)* | P7 | medium | no |
| 22 | `modules/hermes.nix` | `customProviders` is `listOf attrs`, so a typo in a row is never caught | P5 | medium | no |
| 23 | `modules/flatpak.nix` | Re-declares 7 upstream `services.flatpak.*` options 1:1 | P6 | medium | no |
| 24 | `modules/polkit.nix` | Hand-written polkit-gnome user unit; HM `services.polkit-gnome` exists | P6 | medium | no |
| 25 | `home/common.nix` ↔ `home/minimal.nix` | ~45 duplicated lines, and the two calibre key scripts have **drifted apart** | P4 | medium | **yes** |
| 26 | `modules/packages.nix` + potato device | Four flat lists, no `extraPackages`; potato re-adds 6 packages from them by hand | P5 | hard | no (if regrouped carefully) |
| 27 | `books`, `comms`, `creative`, `media`, `office`, `torrent`, `ai` | Same ~30-line shape × 7; potato pays for it with bool soup *(carried)* | P4 | hard | no |
| 28 | `modules/kanata/kanata.nix` | Custom `kanata-main` service; `services.kanata` exists upstream | P6 | hard | **yes** (unverified) |

---

## Easy

### 1. tmux accent options are never read — P1
`modules/tmux.nix:13-22` declares `accent` (`#9CA3AF`) and `accentSecondary` (`#6B7280`) with
types and descriptions. Nothing reads `cfg.accent`: lines 103-115 hardcode the same hex values.
Setting the option on a device today changes nothing, and nothing tells you that.

**Why it matters:** an option nobody reads is worse than having no option at all.

**Hint:** inside the `''…''` string, `${cfg.accent}` interpolates like any other Nix value. Find
every literal `#9CA3AF` / `#6B7280` in `extraConfig` and replace it with the option. For a bonus
P1 step, swap `types.str` for `types.strMatching` with a hex-colour regex, so a typo fails at
eval time instead of turning the status bar black.

### 2. `mkEnableOption` descriptions that read badly — P1
`mkEnableOption "X"` renders as "Whether to enable X.". Eval output:
- `polkit.nix:11` → "Whether to enable **Enable** polkit."
- `virtualization.nix:204` → "Whether to enable **Enable** virtualization support for libvirt qemu/kvm."
- `books.nix:12` "Books Apps on my nix", `office.nix:13` "Office suite for Nixos", `comms.nix:12` "Comms package" say nothing about what gets installed.

**Hint:** write the argument as a noun phrase that completes "Whether to enable …". Check your
result with `nix eval .#nixosConfigurations.potato.options.workstation.polkit.enable.description`.

### 3. HM ssh default-config warning, on both hosts — P6 *(carried from nixos-audit.md P2)*
`config.warnings` is **identical on prometheus and potato**: *"`programs.ssh` default values will
be removed… set `programs.ssh.enableDefaultConfig` to false"*. It comes from `home/ssh.nix`,
which both hosts import. The `matchBlocks` half of the audit item was fixed in 3b2352e; this half
was not.

**Hint:** set the flag the warning names. Then look up what HM's defaults were (the HM option
docs list them) and decide which ones you still want under `settings."*"`. Run the warnings eval
again until it returns `[]` for both hosts.

### 4. Port 22 opened twice — P6 *(carried from nixos-audit.md P4)*
`modules/ssh.nix:25` adds 22 to `networking.firewall.allowedTCPPorts`. Evaluated
`services.openssh.openFirewall` is **true** on both hosts (the upstream default), and that option
already opens `services.openssh.ports`.

**Hint:** delete one line. Then explain to yourself why the upstream way is better: if you ever
change `ports`, which of the two keeps the firewall correct?

### 5. LocalSend has an upstream module — P6
`modules/localsend.nix:13-15` installs `pkgs.localsend` and opens TCP+UDP 53317 by hand.
Verified upstream:
- `programs.localsend.enable`: "Whether to enable localsend, an open source cross-platform alternative to AirDrop."
- `programs.localsend.openFirewall`: "Whether to enable opening the firewall port 53317 for receiving files."

**Hint:** keep your `workstation.localsend.enable` switch and make its body set the two upstream
options. Compare `networking.firewall.allowedTCPPorts` before and after on potato. It should
still contain 53317, which tells you it's a pure refactor.

### 6. Leftover hand-built `/bin` paths — P6
3ce7e5b converted most of these, but six remain (`grep -rn '}/bin/' modules`):
- `modules/clipboard.nix:35`: `${config.programs.niri.package}/bin/niri`
- `modules/stt.nix:147`: `${whisperCpp}/bin/whisper-cli`
- `modules/stt.nix:334`: `${whisperCpp}/bin/whisper-server`
- `modules/stt.nix:367`: `${unmuteScript}/bin/stt-unmute-mic`
- `modules/kanata/kanata.nix:198`: `${switchScript}/bin/kanata-switch`
- `modules/kanata/kanata.nix:205`: `${corneReset}/bin/corne-reset`

(`polkit.nix:61` uses `libexec/`, which `getExe` doesn't cover, so leave that one.)

**Hint:** `lib.getExe` works on any derivation with `meta.mainProgram`, and
`writeShellScriptBin` sets that for you. `lib.getExe'` takes the binary name as a second argument
for packages that ship several binaries, like whisper-cpp. For the sudo rules in kanata, check that
the rendered `/etc/sudoers` path is the same before and after:
`nix eval --raw .#nixosConfigurations.prometheus.config.security.sudo.extraRules --apply builtins.toJSON`.

### 7. kanata layout files written out by hand — P4
`modules/kanata/kanata.nix:21-26` defines `layoutNames`, and line 20 even says "add new .kbd
files here **and** to the enum below". Lines 131-134 then hand-write one `environment.etc` entry
per layout. Adding a layout means editing two places, and forgetting the second one breaks
`kanata-switch` at runtime, not at build time.

**Hint:** you want an attrset whose keys are `"kanata/${name}.kbd"`, built from a list.
`lib.listToAttrs` + `map` (or `lib.genAttrs` and then rename the keys) does this. A path like
`./. + "/${name}.kbd"` builds the source from the name. Saves 3 lines, but the real gain is
having one source of truth.

### 8. `micmute-led-off` is a service for one sysfs write — P6
`devices/laptop/prometheus/default.nix:226-236` defines a oneshot unit that runs bash to `echo 0`
into `/sys/class/leds/platform::micmute/brightness`. potato already uses the lighter idiom for the
same kind of job: `systemd.tmpfiles.rules` with a `w` line (potato `default.nix:37-41`, the RAPL
caps).

**Hint:** copy potato's pattern. **Unverified:** whether the ThinkPad ACPI driver resets the LED
*after* `systemd-tmpfiles-setup` runs. If the LED comes back on after a reboot, the unit's
ordering was doing real work, and that's a good thing to find out.

### 9. ventoy's insecure exemption is global — P3
`modules/packages.nix:140` sets `nixpkgs.config.permittedInsecurePackages = [ "ventoy-1.1.17" ]`
unconditionally, but ventoy is only in `appsPackages` (line 96). Eval:

```
prometheus permittedInsecure: ventoy-1.1.17    (apps = true, ventoy installed)
potato     permittedInsecure: ventoy-1.1.17    (apps = false, ventoy NOT installed)
```

So potato carries a security exemption for a package it doesn't have. `trynix.md` #3 already
sketched this.

**Hint:** the option is a list, and lists from different definitions get concatenated. So
`lib.optionals <the same condition that installs ventoy> [ … ]` is all you need. Re-run the eval:
potato should print an empty list and prometheus should not change.

### 10. kanata's polkit rules live in polkit.nix — P3 *(fprint part carried from nixos-audit.md P3 #5)*
`modules/polkit.nix:35-51` holds two rules that exist only for kanata (`kanata-main.service`,
`kanata-switch`). If you turn kanata off, the rules stay. If you turn polkit off, kanata silently
loses them. Lines 28-33 grant fprint enrollment, but `services.fprintd` is off on both hosts.

**Hint:** `security.polkit.extraConfig` has type `lines`, so several modules can each add to it.
Move the two kanata rules into `kanata.nix` under its existing `mkIf cfg.enable`. Then decide
whether the fprint rule should be deleted or gated on `config.services.fprintd.enable`.

### 11. `extraGroups` lists groups other modules own — P3 *(borg/input carried from nixos-audit.md P3 #2)*
`modules/baseline.nix:68-75`. Eval of `users.groups` and `users.users.sid.extraGroups`:

```
prometheus: libvirtd=true  borg=false   extraGroups: … libvirtd borg input uinput (input twice)
potato:     libvirtd=false borg=false   extraGroups: … libvirtd borg input uinput (input twice)
```

On potato, `libvirtd` doesn't exist because virtualization is off. `borg` doesn't exist on either
host. `input` comes from both baseline and `kanata.nix:216-219`.

**Hint:** same shape as #9 and #10. `extraGroups` is a list that merges, so
`modules/virtualization.nix` can add `libvirtd` itself under its `mkIf`. Delete `borg`. Keep
`input` in only one place, and ask yourself which module needs it.

### 12. potato needs three `mkForce`s against baseline — P2 (priority)
potato `default.nix:120,127,128`:
`hardware.enableAllFirmware = lib.mkForce false`,
`services.tailscale.enable = lib.mkForce false`,
`hardware.bluetooth.powerOnBoot = lib.mkForce false`.
They are needed because `modules/baseline.nix:36,80,127` set plain values (priority 100), and a
device's plain value would *conflict* instead of winning. `mkForce` works, but it's a sledgehammer:
nothing can override it later, and it reads like "something is fighting here".

**Hint:** two ways to fix it, and both are worth trying:
(a) wrap those three in baseline with `lib.mkDefault`, so potato can write plain `false`.
(b) do what `baseline.webcam` (line 14) already does: add a bool option with `default = true` and
use it in baseline. (b) documents itself, while (a) is less code. After either one, potato should
have no `mkForce` left.

### 13. Defaults that disagree, and defaults restated — P1
- `modules/comms.nix:17` sets `element` to default **true**, but the profile (`workstation.nix:112`) forces `mkDefault false`. `modules/media.nix:17` sets `feishin` to default **true**, and the profile (`:116`) sets it false. The module's declared default is never the value you actually get.
- `profiles/workstation.nix:117` sets `media.jellyfin = mkDefault true`, which is the module default already.
- potato `default.nix:148-153` restates `niri.enable`, `universalClipboard.enable`, `stt.enable`, `localsend.enable = true`, all of which the profile already defaults to true. The comment above them says "trim further", but these lines add nothing.
- Both devices set `books.enable = true` (prometheus `:116`, potato `:187`). The profile doesn't, so it now belongs in the profile.
- prometheus `:119` comment says the Jellyfin server is "Not in the profile: only this host has the library on it". potato now runs it too, so the comment is stale.

**Hint:** rule of thumb: **a module's default is what most hosts want, the profile picks a role,
and the device only lists exceptions**. For each line, ask which of those three layers it belongs
in, then move or delete it. Check with `nix eval …config.workstation.media` on both hosts that the
resolved values didn't change.

### 14. Same package installed in two places — P2 (partly carried from nixos-audit.md P4)
From `nix eval` of `environment.systemPackages` vs HM `home.packages`:

| Package | Where | Host |
|---|---|---|
| Vial | `packages.nix:97` (apps) **and** `kanata/kanata.nix:116` (+ its udev rules) | prometheus |
| feh | `packages.nix:93` **and** `home/image-viewer.nix:13` | prometheus |
| swayidle | `modules/niri.nix:45` **and** HM `services.swayidle` (`home/niri.nix:55`) | both |
| starship, direnv, oh-my-zsh, git | `packages.nix:31,59,41,24` **and** HM `programs.*` | both *(carried)* |
| ripgrep, shellcheck | `nixvim.nix:18` / `packages.nix:122` **and** `emacs/hm.nix:62-79` | prometheus *(carried)* |

**Hint:** for each pair, decide which module *integrates* the package (owns its udev rules, its
service, its shell hook). That module keeps it and the flat list loses it. Vial is the textbook
case: kanata already does the full P2 (package + `services.udev.packages`), so remove it from
`appsPackages`. Re-run the duplicate eval afterwards. The project-owned names should be gone, and
what's left (glibc, bind, …) comes from upstream modules.

### 15. Script helpers on PATH that the scripts don't need — P2
`modules/stt.nix:308-322` adds `wtype libnotify sox gawk bc curl python3` to systemPackages, and
`modules/clipboard.nix:100-104` adds `wtype jq`. But every use inside `sttScript` and `clipScript`
already goes through `lib.getExe` / `lib.getExe'`, so it's a store path. The PATH copies are only
for you at the terminal. They also show up as `wtype gawk curl python3 jq` in the
systemPackages duplicate list.

**Behavior change:** yes. On potato `dev = false`, so `stt.nix` is the only thing putting `python3`
on PATH. Remove it and `python3` disappears from potato's shell.

**Hint:** a module should install only what its *user* calls, which here means the scripts
themselves. Decide on purpose which helpers you still want interactively, and put those in a tools
list, not in stt.

---

## Medium

### 16. `hardwareDecodingCodecs` as 10 bools → a list of enums — P1
`modules/jellyfin.nix:120-140` types it as `attrsOf bool`, so potato `default.nix:209-220` has to
write out all ten codecs, six of them `= false`. A typo such as `hevc10Bit = true` isn't caught,
because `attrsOf` accepts any key.

**Hint:** expose `types.listOf (types.enum [ "h264" "hevc" … ])` to the device, so potato writes
just the four it supports. Inside the module, turn the list back into the attrset upstream wants:
`lib.genAttrs` over the full codec list, with each value being "is it in the user's list?"
(`builtins.elem`). Keeping the full codec list in a `let` lets the enum and `genAttrs` share it.
Verify with `nix eval …config.services.jellyfin.transcoding.hardwareDecodingCodecs` on both hosts:
the output should be byte-identical to today.

### 17. Lid-switch policy copy-pasted — P1
prometheus `default.nix:238-246` and potato `default.nix:93-97` both set the same three logind
keys. They differ only in `HandleLidSwitchExternalPower` (`"suspend"` vs `"ignore"`).

**Hint:** a typed option such as `workstation.laptop.lidOnAC` with
`types.enum [ "suspend" "ignore" "lock" … ]` whose values *are* the logind strings, so you can
pass it straight through with no lookup. Put the shared two keys in the module, and leave each
device a one-liner. Before writing the enum, check which values logind accepts for
`HandleLidSwitch` in `man logind.conf`.

### 18. zram + sysctl block copy-pasted — P2
prometheus `default.nix:76-100` and potato `default.nix:101-112` both enable `zramSwap` with
`algorithm = "zstd"` and set `vm.swappiness = 180`, `vm.page-cluster = 0`. Only
`memoryPercent`/`priority` differ, plus prometheus's two extra watermark sysctls.

**Hint:** a small `workstation.zram` module where one switch sets `zramSwap.*` **and**
`boot.kernel.sysctl` (that's P2). Give it a typed `memoryPercent` option. prometheus's watermark
lines can stay in its device file, since `boot.kernel.sysctl` is an attrset and merges. Verified
upstream: `zramSwap.enable` exists ("Enable in-memory compressed devices and swap space provided
by the zram kernel module").

### 19. Bare packages that have an upstream `enable` — P6
All verified with `nix eval …options.<path>.description`:

| Package (where) | Upstream option | What the option adds |
|---|---|---|
| `safeeyes` (`packages.nix:92`) | `services.safeeyes.enable` | autostart with the session. potato already uses it (`:88`); prometheus only gets the binary |
| `blueman` (`packages.nix:73`) | `services.blueman.enable` | D-Bus/polkit integration for the manager |
| `appimage-run` (`packages.nix:61`) | `programs.appimage.enable` + `.binfmt` | run `./foo.AppImage` directly |
| `gamescope` (`packages.nix:108`) | `programs.gamescope.enable` | capability wrapper (`capSysNice`) |
| `nh` (`packages.nix:58`) | `programs.nh.enable`, `programs.nh.clean.enable` | `NH_FLAKE` and a clean timer *(carried, audit P7 #2)* |

**Behavior change:** yes. Safe Eyes would start running on prometheus, and blueman's comment in
`packages.nix:67-70` says its applet was split out on purpose (~120 MB). Check what
`services.blueman.enable` actually autostarts before you flip it.

**Hint:** `safeeyes` is the best one to start with. It's a P6 that also removes a host
difference. Gamescope belongs in `gaming.nix` (next to `programs.gamemode`), not in a flat apps
list.

### 20. `stt.cleanup` should own Ollama — P7 (+P2)
`modules/stt.nix:289-304` declares `cleanup`, `cleanupModel` and `ollamaUrl`, but leaves the actual
Ollama service to the device. prometheus `default.nix:45-48` runs `services.ollama` with
`qwen2.5:3b` preloaded while `stt.cleanup = false` (`:110`). Eval: `ollama: true, stt.cleanup: false`.
That's a resident service plus a ~2 GB model with no consumer on the host with documented OOM kills.
(nixos-audit.md P3 #8 flagged the waste; this is the module-shaped fix.)

**Behavior change:** yes on prometheus, because Ollama stops when cleanup is off.

**Hint:** turn stt's `config = mkIf cfg.enable { … }` into `mkIf cfg.enable (mkMerge [ base
(mkIf cfg.keepWarm { …whisper-server… }) (mkIf cfg.cleanup { services.ollama… }) ])`. The cleanup
branch should enable Ollama and add `cfg.cleanupModel` to `services.ollama.loadModels` (verified
upstream: "Download these models using `ollama pull` as soon as `ollama.service` has started").
The model tag then lives in one place instead of two.

### 21. gaming.nix: Steam options when Steam is off — P7 *(graphics part carried from nixos-audit.md P4)*
`modules/gaming.nix:45-49` always sets `programs.steam.enable = cfg.steam` along with the
firewall sub-options, even on potato where `steam = false`. Lines 53-54 set
`hardware.graphics.enable/enable32Bit`, which prometheus *also* sets (`default.nix:51-53`).
prometheus's `hardware.graphics.extraPackages` contains `vulkan-tools`, a CLI and not a driver,
and `gaming.nix:60` installs it as well.

**Hint:** an `mkMerge` with a base branch (graphics, gamemode, packages) and a `mkIf cfg.steam`
branch that holds all the `programs.steam.*`. Then delete the device's duplicate graphics lines,
and `vulkan-tools` from `extraPackages`. Verify that `hardware.graphics.enable32Bit` is still
`true` on both hosts. potato's Wine games need it.

### 22. `hermes.customProviders` is untyped rows — P5
`modules/hermes.nix:19-23`: `types.listOf types.attrs`. prometheus `default.nix:172-185` passes
rows with `name`, `base_url`, `api_key`, `models`. A misspelt `baseurl` passes eval and only fails
inside Hermes at request time.

**Hint:** this is P5 on the option side: rows with several fields, written as
`types.listOf (types.submodule { options = { name = …; base_url = …; models = …; }; })`. Give
`models` a `listOf str` type and `api_key` a default. Test it by misspelling a field on purpose
and watching eval reject it.

### 23. flatpak.nix mirrors upstream options 1:1 — P6
`modules/flatpak.nix:14-82` re-declares `remotes`, `packages`, `overrides` (with a hand-copied
21-line nested type), `veryVerbose`, `flatpakDir`, `alwaysRunOnActivation`, `onCalendar`, then
copies each one into `services.flatpak.*` (`:88-96`). All of these exist upstream (eval:
`attrNames options.services.flatpak` lists them). The renamed `forceRunOnActivation` from the
audit is an example of what this costs you: every upstream rename has to be mirrored here by hand.

**Hint:** keep only what the wrapper actually *adds*: the enable switch, the
`flatpak-repo` mkForce (line 86), and perhaps your default package list. Have the profile set
`services.flatpak.packages` / `onCalendar` directly. Roughly 60 lines go away.

### 24. Hand-written polkit-gnome unit → HM service — P6
`modules/polkit.nix:54-66` defines `systemd.user.services.polkit-gnome-authentication-agent-1`
by hand, with a long comment about avoiding the autostart race. Verified upstream in Home Manager:
`services.polkit-gnome.enable`, "Whether to enable GNOME Policykit Agent."

**Hint:** this is an HM option, so it goes in an HM file (both hosts import `home/niri.nix`) and
stays gated however you like. After switching, run `systemctl --user --failed` and confirm the
autostart race from the comment didn't come back. Read HM's module source first, so you know its
unit name and `WantedBy`.

### 25. `home/common.nix` and `home/minimal.nix` duplicate each other, and have drifted — P4
Both define `home.{username,homeDirectory,stateVersion}`, `NH_FLAKE`, `programs.home-manager`,
`programs.git` (identical, including the gh helper), `programs.starship`, `programs.btop`,
`mpv/input.conf`, `zathura/zathurarc`, `toggle-monitor-tv`, `videos-tidy`, and the calibre
activation script. About 45 lines.

**They have already drifted:** `common.nix:184-187` binds calibre **up/down** to `n`/`e`, while
`minimal.nix:98-101` binds **pageup/pagedown** to `n`/`e` (with shift-space). Same script, two
behaviours, and probably nobody chose that on purpose.

Separately, `common.nix:102-151` has 11 `home.file.".local/bin/<x>" = { source = ../scripts/<x>;
executable = true; }` blocks with identical shape (~50 lines).

**Hint:** (a) pull the shared part into e.g. `home/base.nix` and have both import it. Pick *one*
calibre binding (that's the behavior change). (b) For the scripts, make a list of names, then use
`lib.genAttrs` or `listToAttrs` to build the `home.file` attrset. Potato's list is a subset, so
the list itself can be the per-host difference. Expect ~50 → ~10 lines for the script block.

---

## Hard

### 26. packages.nix: flat lists, no escape hatch; potato rebuilds them by hand — P5
`modules/packages.nix:11-128` is four flat lists toggled by four bools. potato turns `apps` and
`toolsExtra` off and then re-adds, by hand in its device file (`:71-80`, `:88`), **six packages
that are in those lists**: `spotify`, `blanket`, `cliamp`, `gnome-maps`, `opencode` (apps) and
`youtube-tui` (toolsExtra), plus `safeeyes` as a service. That's a strong sign the groups are too
coarse. Meanwhile ventoy (#9) and Vial (#14) each drag side-config along that their list can't
own.

**Hint:** turn the lists into a *table of rows* (P5), e.g. `sysmon`, `diagnostics`, `toys`,
`media-cli`, `desktop-apps`, … (`trynix.md` already sketches several). Give each row `packages`,
`default`, and optional side-config such as `insecure = [ "ventoy-1.1.17" ]`. Generate the enable
options with `mapAttrs` (P4), and add one `extraPackages` option (`listOf package`, default `[]`).
Then potato's device file becomes "turn on rows X, Y + extraPackages [ corsix-th openttd … ]"
instead of a hand-copied list. Check with the systemPackages name eval before and after, and diff
the two outputs.

### 27. Seven app modules with the same ~30-line shape — P4 *(carried from nixos-audit.md P4)*
`books.nix` (34 lines), `comms.nix` (34), `creative.nix` (30), `media.nix` (43), `office.nix`
(31), `torrent.nix` (28), `ai.nix` (38) = **238 lines**. Each is `enable` + N ×
`mkEnableOption "X" // { default = …; }` + `optionals cfg.x [ pkgs.x ]`. Some also have an option
name that differs from the package name (`telegram` → `telegram-desktop`, `obs` → `obs-studio`,
`jellyfin` → `jellyfin-desktop`), which is exactly what a row field is for.

potato pays for this shape: to get *only* mpv it writes 6 lines (`:171-179`), and to get only
Lutris, 7 (`:160-168`). That's because every app defaults to true, so a device has to opt *out* of
everything else.

**Estimated saving:** a shared helper (~25 lines, e.g. under `lib/`) plus ~10-line call sites
→ ~95 lines, saving **~140 lines**. potato's media/gaming blocks shrink too if you also expose a
P1 alternative such as `apps = listOf (enum (attrNames table))`.

**Hint:** start with `torrent.nix` and `creative.nix`, the smallest ones. Write a function that
takes `{ name, description, apps }`, where `apps` is an attrset of rows
`{ package; default ? true; }`, and returns a *module* (`{ config, lib, … }: { options…; config…; }`).
Use `mapAttrs` for options and `attrValues` + `filterAttrs` for packages. Leave `gaming.nix` and
`browser.nix` out, since they set more than packages. Verify that systemPackages are unchanged
after converting each file.

### 28. Custom kanata service vs upstream `services.kanata` — P6
`modules/kanata/kanata.nix:137-189` hand-writes `kanata-main` (hardening "adapted from nixpkgs
kanata module", line 161). Upstream exists: `services.kanata.enable`, and
`services.kanata.keyboards.<name>` takes `configFile`, `devices`, `extraArgs`, `extraDefCfg`,
`port` (verified via `getSubOptions`).

**Why it's hard:** your service exists to support *runtime* layout switching through the mutable
`/var/lib/kanata/current.kbd` symlink, and polkit/sudo rules name `kanata-main.service`.
**Unverified:** whether the upstream unit (and its hardening) can read a symlink outside the store
via `configFile`, and whether a typed `path` would copy it into the store at eval time instead.
If it can't, the right call is to keep the custom unit, and that's a valid result of this
exercise.

**Hint:** read the upstream module source (`nix eval --raw
.#nixosConfigurations.prometheus.options.services.kanata.enable.declarations`) and compare its
unit with yours line by line before changing anything.

---

## Top 3 to do first

1. **#9: ventoy exemption into its branch (P3).** One line, and the eval proves the bug: potato
   currently permits an insecure package it doesn't install. It teaches the core P3 idea (list
   options merge, so a module can own its exemption), and you can check it in seconds with
   `nix eval …config.nixpkgs.config.permittedInsecurePackages`. #10 and #11 are the same move, so
   do them right after.
2. **#16: Jellyfin codecs as a list of enums (P1).** Self-contained, potato-motivated (10 lines
   become 1), and it practises enum, `genAttrs` and `elem`, with a byte-for-byte eval check that
   it did nothing else.
3. **#20: stt owns Ollama via mkMerge (P7).** Your first real `mkMerge`/`mkIf` branch structure,
   with a dependency moving into the module that needs it. It also gives prometheus back a
   resident service and ~2 GB of model it isn't using. It's the bridge to the bigger P4/P5
   refactors (#26, #27).
