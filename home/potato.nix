# Home Manager for potato. Kept separate from common.nix/zsh.nix, which pull in
# the full workstation tool set.
{ hostName, ... }:
{
  home = {
    username = "sid";
    homeDirectory = "/home/sid";
    stateVersion = "25.05";
    sessionVariables.EDITOR = "nvim";
  };

  programs.home-manager.enable = true;
  programs.zsh = {
    enable = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;
    shellAliases = {
      nv = "nvim";
      nre = "nh os switch ~/nixos -H ${hostName}";
    };
  };
  programs.starship.enable = true;
  programs.fzf.enable = true;
  programs.git = {
    enable = true;
    settings.user = {
      name = "vksarchy";
      email = "vks@tutamail.com";
    };
  };

  xresources.properties."Xft.dpi" = 168;
  xdg.configFile."oxwm/config.lua".source = ../config/oxwm/config.lua;
}
