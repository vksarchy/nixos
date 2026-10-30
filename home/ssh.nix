# SSH client aliases (`ssh op`, `ssh gp`, ...), shared by every host --
# including potato, whose HM import list skips common.nix.
{ ... }:
{
  programs.ssh = {
    enable = true;
    # settings, not matchBlocks: the latter is deprecated. Note the keys are
    # upstream ssh_config(5) directive names now (HostName, not hostname), and
    # a bare attribute name becomes a `Host <name>` header on its own.
    settings = {
      "op" = {
        HostName = "192.168.1.5";
        Port = 8022;
        User = "u0_a511";
        IdentityFile = "~/.ssh/id_ed25519";
      };
      "gp" = {
        HostName = "192.168.1.20";
        Port = 8022;
        User = "u0_a231";
        IdentityFile = "~/.ssh/id_ed25519";
      };
      "potato" = {
        HostName = "192.168.1.24";
        User = "sid";
        IdentityFile = "~/.ssh/id_ed25519";
      };
      "prometheus" = {
        HostName = "192.168.1.23";
        User = "sid";
        IdentityFile = "~/.ssh/id_ed25519";
      };
    };
  };
}
