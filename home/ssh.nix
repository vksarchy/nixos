# SSH client aliases (`ssh op`, `ssh gp`, ...), shared by every host.
{ ... }:
{
  programs.ssh = {
    enable = true;

    # home-manager injects its own `Host *` block of ten directives unless this
    # is off, and warns that they will be removed upstream.  Eight of the ten
    # only restated OpenSSH's own built-in defaults -- verified by diffing
    # `ssh -G` with and without the block -- so they are dropped rather than
    # copied into settings."*" below, which keeps the two that did differ.
    enableDefaultConfig = false;

    # settings, not matchBlocks: the latter is deprecated. Note the keys are
    # upstream ssh_config(5) directive names now (HostName, not hostname), and
    # a bare attribute name becomes a `Host <name>` header on its own.
    settings = {
      "*" = {
        # Without this OpenSSH also consults the legacy ~/.ssh/known_hosts2.
        UserKnownHostsFile = "~/.ssh/known_hosts";
        # Inert while ControlMaster is off (it is), but kept so that turning
        # multiplexing on later doesn't need a socket path picked as well.
        ControlPath = "~/.ssh/master-%r@%n:%p";
      };
      "op" = {
        HostName = "192.168.1.7";
        Port = 8022;
        User = "u0_a511";
        IdentityFile = "~/.ssh/id_ed25519";
      };

      # Daily-driver laptop, this repo's devices/laptop/tomato.
      "tomato" = {
        HostName = "192.168.1.13";
        User = "sid";
        IdentityFile = "~/.ssh/id_ed25519";
      };

      # The 2015 MacBook Pro, this repo's devices/laptop/potato. The IP holds
      # only while the DHCP lease does.
      "potato" = {
        HostName = "192.168.1.23";
        User = "sid";
        IdentityFile = "~/.ssh/id_ed25519";
      };

      # Fedora desktop that replaced karuppu, added 2026-11-26. Its NIC uses a
      # randomized MAC, so this IP holds only while the lease (or a router
      # reservation) does.
      "fedoran" = {
        HostName = "192.168.1.4";
        User = "sid";
        IdentityFile = "~/.ssh/id_ed25519";
      };

      # NixOS desktop (gaming box), this repo's devices/desktop/karuppu.
      "karuppu" = {
        HostName = "192.168.1.18";
        User = "sid";
        IdentityFile = "~/.ssh/id_ed25519";
      };

      "gp" = {
        HostName = "192.168.1.10";
        Port = 8022;
        User = "u0_a231";
        IdentityFile = "~/.ssh/id_ed25519";
      };
    };
  };
}
