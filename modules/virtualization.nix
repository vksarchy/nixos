{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  cfg = config.workstation.virtualization;
  vm = cfg.windowsVm;

  # ── Why the firmware paths are explicit ──
  # Upstream libvirt normally picks a UEFI build by reading the firmware
  # descriptor JSONs in /run/libvirt/qemu/firmware/.  NixOS does not ship
  # those, so `<os firmware='efi'>` + <firmware> feature flags silently has
  # nothing to resolve against.  Pointing <loader>/<nvram> straight at the
  # nix-ovmf symlink farm sidesteps the whole mechanism and is stable across
  # qemu bumps (the symlinks are regenerated, the paths are not).
  #
  # edk2-x86_64-secure-code.fd (not plain -code.fd) is what makes the guest
  # report Secure Boot as *available*, which is half of what the Win11
  # installer's hardware check demands; the TPM below is the other half.
  # It pairs with the i386 vars template -- that asymmetry is correct and is
  # how qemu ships them.
  ovmf = "/run/libvirt/nix-ovmf";

  # libvirt ships a "default" NAT network, but only as mutable state created
  # on first daemon start -- a fresh machine can come up without it, or with
  # it inactive.  Carrying our own definition makes the outcome the same
  # everywhere.  The MAC is fixed so the bridge keeps one identity.
  networkXml = pkgs.writeText "libvirt-net-default.xml" ''
    <network>
      <name>default</name>
      <forward mode='nat'/>
      <bridge name='virbr0' stp='on' delay='0'/>
      <ip address='192.168.122.1' netmask='255.255.255.0'>
        <dhcp>
          <range start='192.168.122.2' end='192.168.122.254'/>
        </dhcp>
      </ip>
    </network>
  '';

  # nixpkgs ships virtio-win extracted, not as an image, so wrap it back into
  # one -- a <disk device='cdrom'> needs a single file, not a directory.  The
  # output carries no runtime reference to the 1.5G extracted tree, so that
  # tree is garbage-collectable and only the ~900M image is retained.
  virtioWinIso =
    pkgs.runCommand "virtio-win.iso"
      {
        nativeBuildInputs = [ pkgs.cdrkit ];
      }
      ''
        genisoimage -o $out -J -r -V virtio-win ${pkgs.virtio-win}
      '';

  guestToolsIso = if vm.guestToolsFromNixpkgs then "${virtioWinIso}" else vm.guestToolsIsoPath;

  # Secure Boot additionally requires SMM, and SMM requires the q35 machine
  # type.  All three move together; changing one alone breaks the guest.
  domainXml = pkgs.writeText "${vm.name}.xml" ''
    <domain type='kvm'>
      <name>${vm.name}</name>
      <!-- Pinned, not generated.  swtpm keys its persistent state directory off
           this UUID (/var/lib/libvirt/swtpm/<uuid>/), so letting libvirt mint a
           fresh one on redefine would orphan the vTPM and take any
           TPM-sealed secret in the guest (BitLocker, Hello PIN) with it. -->
      <uuid>${vm.uuid}</uuid>
      <metadata>
        <libosinfo:libosinfo xmlns:libosinfo="http://libosinfo.org/xmlns/libvirt/domain/1.0">
          <libosinfo:os id="http://microsoft.com/win/11"/>
        </libosinfo:libosinfo>
      </metadata>

      <memory unit='MiB'>${toString vm.memoryMb}</memory>
      <currentMemory unit='MiB'>${toString vm.memoryMb}</currentMemory>
      <vcpu placement='static'>${toString vm.vcpus}</vcpu>

      <os>
        <type arch='x86_64' machine='q35'>hvm</type>
        <loader readonly='yes' secure='yes' type='pflash' format='raw'>${ovmf}/edk2-x86_64-secure-code.fd</loader>
        <nvram template='${ovmf}/edk2-i386-vars.fd' templateFormat='raw' format='raw'>/var/lib/libvirt/qemu/nvram/${vm.name}_VARS.fd</nvram>
        <!-- hd before cdrom deliberately.  On a fresh disk there is no EFI
             system partition, so UEFI finds no boot entry and falls through to
             the DVD by itself; once Windows is installed it boots straight off
             the disk instead of sitting on "Press any key to boot from CD".
             Reversing these gives a 5s stall on every single boot, forever. -->
        <boot dev='hd'/>
        <boot dev='cdrom'/>
        <bootmenu enable='yes'/>
      </os>

      <features>
        <acpi/>
        <apic/>
        <!-- Hyper-V enlightenments: these are what keep a Windows guest from
             burning host CPU on spinlocks and timer emulation. -->
        <hyperv mode='custom'>
          <relaxed state='on'/>
          <vapic state='on'/>
          <spinlocks state='on' retries='8191'/>
          <vpindex state='on'/>
          <runtime state='on'/>
          <synic state='on'/>
          <stimer state='on'/>
          <frequencies state='on'/>
          <tlbflush state='on'/>
          <ipi state='on'/>
          <avic state='on'/>
        </hyperv>
        <vmport state='off'/>
        <smm state='on'/>
      </features>

      <cpu mode='host-passthrough' check='none' migratable='on'/>

      <!-- Windows expects the RTC in local time; UTC makes the guest clock
           jump by the timezone offset on every boot. -->
      <clock offset='localtime'>
        <timer name='rtc' tickpolicy='catchup'/>
        <timer name='pit' tickpolicy='delay'/>
        <timer name='hpet' present='no'/>
        <timer name='hypervclock' present='yes'/>
      </clock>

      <on_poweroff>destroy</on_poweroff>
      <on_reboot>restart</on_reboot>
      <on_crash>destroy</on_crash>

      <devices>
        <!-- SATA, not virtio: virtio needs a driver injected during setup
             ("Load driver" on the disk-selection screen) because Windows has
             no in-box virtio-blk.  SATA is slower but the installer sees it
             immediately.  Same reasoning for e1000e over virtio-net below. -->
        <disk type='file' device='disk'>
          <driver name='qemu' type='qcow2' cache='writeback' discard='unmap'/>
          <source file='${vm.diskPath}'/>
          <target dev='sda' bus='sata'/>
        </disk>
        <disk type='file' device='cdrom'>
          <driver name='qemu' type='raw'/>
          ${lib.optionalString (vm.isoPath != null) "<source file='${vm.isoPath}'/>"}
          <target dev='sdb' bus='sata'/>
          <readonly/>
        </disk>
        <!-- Second drive for the virtio-win guest tools.  Kept permanently
             attached rather than swapped into sdb, because the QXL display
             driver it carries has to be reinstalled after a Windows feature
             update resets the display adapter, and hunting for the ISO again
             each time is the annoying part. -->
        <disk type='file' device='cdrom'>
          <driver name='qemu' type='raw'/>
          ${lib.optionalString (guestToolsIso != null) "<source file='${guestToolsIso}'/>"}
          <target dev='sdc' bus='sata'/>
          <readonly/>
        </disk>

        <controller type='usb' index='0' model='qemu-xhci' ports='15'/>
        <controller type='sata' index='0'/>
        <controller type='virtio-serial' index='0'/>

        <interface type='network'>
          <source network='default'/>
          <model type='e1000e'/>
        </interface>

        <!-- TPM 2.0 is a hard Win11 install requirement; swtpm provides it.
             Needs virtualisation.libvirtd.qemu.swtpm.enable below. -->
        <tpm model='tpm-crb'>
          <backend type='emulator' version='2.0'/>
        </tpm>

        <graphics type='spice'>
          <listen type='none'/>
          <image compression='off'/>
        </graphics>
        <video>
          <model type='qxl' ram='65536' vram='65536' vgamem='16384' heads='1' primary='yes'/>
        </video>
        <sound model='ich9'/>
        <audio id='1' type='spice'/>

        <!-- SPICE agent channel: does nothing until spice-guest-tools is
             installed inside Windows, then gives clipboard sharing and
             automatic resolution resize. -->
        <channel type='spicevmc'>
          <target type='virtio' name='com.redhat.spice.0'/>
        </channel>
        <redirdev bus='usb' type='spicevmc'/>
        <redirdev bus='usb' type='spicevmc'/>

        <!-- Absolute pointer; without it the mouse drifts out of sync in the
             console because PS/2 only reports relative motion. -->
        <input type='tablet' bus='usb'/>
        <input type='mouse' bus='ps2'/>
        <input type='keyboard' bus='ps2'/>

        <memballoon model='virtio'/>
      </devices>
    </domain>
  '';
in
{
  options.workstation.virtualization = {
    enable = lib.mkEnableOption "Enable virtualization support for libvirt qemu/kvm";

    windowsVm = {
      enable = lib.mkEnableOption ''
        Declaratively define a Windows 11 libvirt domain (UEFI Secure Boot +
        TPM 2.0). Defines the VM and creates its empty disk; installing
        Windows into it is still a manual, interactive step
      '';

      name = lib.mkOption {
        type = lib.types.str;
        default = "win11";
        description = "libvirt domain name.";
      };

      uuid = lib.mkOption {
        type = lib.types.str;
        default = "8f3d00e8-e646-4215-8f59-a96f5e06f033";
        description = ''
          Pinned domain UUID. Keep this stable: swtpm stores the emulated
          TPM's state under this UUID, so changing it destroys any
          TPM-sealed secret inside the guest.
        '';
      };

      memoryMb = lib.mkOption {
        type = lib.types.int;
        default = 6144;
        description = "Guest RAM in MiB. Win11 needs 4096 minimum.";
      };

      vcpus = lib.mkOption {
        type = lib.types.int;
        default = 4;
        description = "Guest vCPU count.";
      };

      diskSize = lib.mkOption {
        type = lib.types.str;
        default = "64G";
        description = ''
          Virtual disk size. Windows 11 setup refuses anything under 64G.
          The qcow2 is sparse, so this costs only what the guest writes
          (~25-30G after install plus first updates). Only used at creation
          time; growing this later needs `qemu-img resize` plus a partition
          resize inside the guest.
        '';
      };

      diskPath = lib.mkOption {
        type = lib.types.str;
        default = "/var/lib/libvirt/images/${vm.name}.qcow2";
        defaultText = "/var/lib/libvirt/images/\${name}.qcow2";
        description = "Backing qcow2. Created if absent, never overwritten.";
      };

      isoPath = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "/home/sid/Downloads/Win11.iso";
        description = ''
          Installer ISO to leave in the virtual DVD drive, or null for an
          empty drive you can load from virt-manager later.

          The path must exist if it is non-null: libvirt refuses to start a
          domain whose cdrom <source> names a missing file ("Cannot access
          storage file"), so pointing this at an ISO you later delete stops
          the VM booting at all. Leave it null except while installing.
        '';
      };

      guestToolsIsoPath = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "/home/sid/Downloads/virtio-win.iso";
        description = ''
          virtio-win ISO, exposed as a second DVD drive.

          Windows ships no driver for the QXL display device, so without this
          it falls back to the Microsoft Basic Display Adapter, which can only
          ever use the resolution UEFI handed it at boot (1280x800 here) and
          cannot change modes at all. Installing virtio-win-guest-tools.exe
          from this ISO replaces it with the real QXL driver, which is what
          unlocks arbitrary resolutions, auto-resize to the virt-manager
          window, and clipboard sharing with the host.
        '';
      };

      guestToolsFromNixpkgs = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = ''
          Build the guest-tools ISO from pkgs.virtio-win instead of reading
          guestToolsIsoPath, making it reproducible on a new machine.

          Off by default because it pins roughly 900M into every system
          generation to serve what is a one-time, manual, in-guest driver
          install -- the same category as installing Windows itself, which is
          already not reproducible. Turn it on if the disk can spare it and
          you would rather not keep a loose ISO around.
        '';
      };

      autostart = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Start the VM at boot. Off by default: it would claim its full RAM allocation on every boot.";
      };
    };
  };

  config = lib.mkIf cfg.enable {

    programs.virt-manager.enable = true;
    virtualisation = {
      libvirtd = {
        enable = true;
        qemu.swtpm.enable = true;
      };
      spiceUSBRedirection.enable = true;
    };

    services = {
      qemuGuest.enable = true;
      spice-vdagentd.enable = true;
    };

    # ── Declarative domain definition ──
    # libvirt keeps domains, networks and pools as mutable state under
    # /var/lib/libvirt, so none of it survives to a fresh machine on its own.
    # This oneshot reconciles that state on every activation.
    #
    # Deliberately one-directional: it re-defines the domain from the XML
    # above each rebuild, so edits made in virt-manager's GUI (RAM, CPU,
    # devices) are reverted on the next `nixos-rebuild switch`. Change the
    # options above instead. Guest *data* is never touched -- only the
    # definition is overwritten, never the qcow2 or the NVRAM.
    systemd.services.libvirt-windows-vm = lib.mkIf vm.enable {
      description = "Define the ${vm.name} libvirt domain declaratively";
      wantedBy = [ "multi-user.target" ];
      after = [ "libvirtd.service" ];
      requires = [ "libvirtd.service" ];

      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };

      path = [
        pkgs.libvirt
        pkgs.qemu-utils
      ];

      script = ''
        set -euo pipefail

        # libvirtd is socket-activated and reports started before its driver
        # is ready to answer; poll rather than race it.
        for _ in $(seq 1 30); do
          virsh -c qemu:///system version >/dev/null 2>&1 && break
          sleep 1
        done

        # The default NAT network ships inactive and non-autostart, which is
        # the single thing most likely to leave a fresh machine's guest with
        # no network at all.
        if ! virsh -c qemu:///system net-info default >/dev/null 2>&1; then
          virsh -c qemu:///system net-define ${networkXml}
        fi
        virsh -c qemu:///system net-autostart default || true
        virsh -c qemu:///system net-start default 2>/dev/null || true

        # Storage pool: not strictly needed since the disk is referenced by
        # absolute path, but virt-manager's UI expects one to exist.
        mkdir -p /var/lib/libvirt/images
        if ! virsh -c qemu:///system pool-info default >/dev/null 2>&1; then
          virsh -c qemu:///system pool-define-as default dir --target /var/lib/libvirt/images
          virsh -c qemu:///system pool-autostart default
        fi
        virsh -c qemu:///system pool-start default 2>/dev/null || true

        # Never clobber an existing disk -- that is the whole Windows install.
        if [ ! -e ${vm.diskPath} ]; then
          qemu-img create -f qcow2 ${vm.diskPath} ${vm.diskSize}
        fi

        virsh -c qemu:///system define ${domainXml}

        # Eject any ISO whose file is not on this machine.  libvirt refuses to
        # start a domain whose cdrom <source> names a missing file ("Cannot
        # access storage file"), which would otherwise make the VM unbootable
        # on a fresh machine that has the config but not the ISOs -- exactly
        # the case when rebuilding this host from the flake.  An ejected drive
        # is empty but present, so media can be inserted later from
        # virt-manager without touching the config.
        ${lib.concatStringsSep "\n        " (
          map
            (d: ''
              if [ -n "${d.path}" ] && [ ! -e "${d.path}" ]; then
                echo "ISO missing, ejecting ${d.dev}: ${d.path}"
                virsh -c qemu:///system change-media ${vm.name} ${d.dev} --eject --config || true
              fi'')
            (
              lib.filter (d: d.path != null) [
                {
                  dev = "sdb";
                  path = vm.isoPath;
                }
                {
                  dev = "sdc";
                  path = guestToolsIso;
                }
              ]
            )
        )}

        ${
          if vm.autostart then
            "virsh -c qemu:///system autostart ${vm.name}"
          else
            "virsh -c qemu:///system autostart --disable ${vm.name} || true"
        }
      '';
    };
  };
}
