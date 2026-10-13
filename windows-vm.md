# Windows 11 VM

Declarative libvirt domain defined by `modules/virtualization.nix`, enabled per
machine via `workstation.virtualization.windowsVm`.

Windows 11 requires **UEFI Secure Boot** and **TPM 2.0**, so the domain pins
`edk2-x86_64-secure-code.fd` with `smm=on` (which forces machine type `q35`)
and an swtpm-backed `tpm-crb` 2.0 device. Those three move together -- changing
one alone makes the installer refuse to run.

Disk and NIC are **SATA + e1000e** on purpose. virtio is faster but Windows has
no in-box virtio-blk driver, so the installer shows no disk until you inject
one. SATA is seen immediately.

## What is reproducible, and what is not

`nixos-rebuild switch` gives you the whole host side: libvirt, swtpm, OVMF,
virt-manager, the `default` NAT network started *and* autostarting, the storage
pool, an empty 64G sparse qcow2, and the domain definition.

It does **not** give you an installed Windows. That lives in the qcow2, which is
guest data, not config. Pick one of the two paths below.

## Setting it up on another NixOS machine

1. Clone this flake, add the host to `flake.nix`, and in its device module set:

   ```nix
   workstation.virtualization.windowsVm = {
     enable = true;
     guestToolsFromNixpkgs = true;   # see note below
   };
   ```

2. `sudo nixos-rebuild switch --flake ~/nixos#<host>`

3. Get Windows into it -- **Option A** or **Option B**.

### Guest-tools ISO: prefer `guestToolsFromNixpkgs` on a new machine

`guestToolsIsoPath` points at a loose file under `~/Downloads` that will not
exist on a fresh machine. `guestToolsFromNixpkgs = true` builds the ISO from
`pkgs.virtio-win` instead, so it is fetched by Nix and always present. It costs
roughly 900M in the system closure, which is why it is off by default.

Either way a missing ISO is no longer fatal: the activation service ejects any
cdrom whose file is absent, leaving an empty drive. Without that, libvirt
refuses to start the domain at all ("Cannot access storage file").

### Option A -- fresh install (~30 min, interactive)

1. Put a Windows 11 ISO somewhere and set `isoPath = "/path/to/win11.iso";`,
   then rebuild.
2. Start the VM in virt-manager and open its console.
3. **Press a key within ~5s** at "Press any key to boot from CD or DVD".
   Miss it and UEFI falls through to "no bootable option" -- just reset and
   catch it, or use the boot menu (enabled).
4. Install Windows as normal.
5. Set `isoPath = null;` and rebuild, to reclaim the ISO's space later.
6. Install the display driver -- see "Guest tools" below.

### Option B -- carry an existing install over (no reinstall)

Shut the VM down **fully** on both ends (a Windows restart is not enough -- the
qemu process must exit), rebuild on the new machine first so the directories
exist, then copy three pieces of root-owned state:

| What | Path | Why |
|---|---|---|
| Disk | `/var/lib/libvirt/images/win11.qcow2` | the install itself |
| UEFI vars | `/var/lib/libvirt/qemu/nvram/win11_VARS.fd` | without it the Windows Boot Manager entry is gone and you land in the UEFI shell |
| vTPM | `/var/lib/libvirt/swtpm/8f3d00e8-e646-4215-8f59-a96f5e06f033/` | TPM-sealed secrets (BitLocker, Hello PIN) |

The qcow2 is sparse -- 64G virtual but only ~22G allocated. Copy it with
`rsync -aS` or `cp --sparse=always`, or a plain `cp` will inflate it to 64G.

The swtpm directory name is the domain UUID, which the module **pins** precisely
so it still matches on the new machine. Do not change `uuid`.

The activation service only runs `qemu-img create` when the disk is absent, so
copying over a freshly created empty qcow2 is safe -- but copy *after* the first
rebuild, replacing the empty file.

**Caveats.** The CPU is `host-passthrough`, so the guest sees the new host's
CPU. Expect Windows to possibly want reactivation, and if you are moving between
very different CPUs (AMD <-> Intel) consider switching to a named CPU model
first. The Windows digital licence is tied to hardware either way.

## Guest tools (display driver)

Without a driver Windows falls back to the *Microsoft Basic Display Adapter*,
which can only use the framebuffer UEFI handed it at boot and **cannot change
modes at all** -- you are stuck at 1280x800 with no other option in the
dropdown. libvirt's `<video><resolution/></video>` does not help; OVMF ignores
qxl's `xres`/`yres`.

The fix is the QXL WDDM driver from virtio-win:

1. In the guest, open the **virtio-win** DVD (it mounts as `E:` when the first
   cdrom is empty).
2. Run `virtio-win-guest-tools.exe`, accept UAC and the EULA, install all
   features. A second stage installs qemu-guest-agent.
3. The resolution changes on its own when the driver loads -- that is the
   signal it worked.
4. Settings -> System -> Display -> Display resolution now lists the full set.
   Pick 1920x1200.

**The "Keep these display settings?" dialog defaults to *Revert*.** Pressing
Enter undoes the change; click *Keep changes* within the 15s timeout.

Clipboard sharing and auto-resize need a guest reboot after install, then
`View -> Fullscreen` in virt-manager makes the guest follow the window.

## Reclaiming space after installing

Deleting an install ISO does not free its blocks while the VM is running --
qemu holds the file open. `df` only drops after a full VM shutdown.

Also set `isoPath = null;` when you delete the ISO. A non-null path to a file
that no longer exists used to make the domain unbootable; the eject guard now
handles it, but the config should still say what is true.
