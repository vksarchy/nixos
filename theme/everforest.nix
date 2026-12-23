# sainnhe's Everforest, dark, medium contrast.
{
  name = "Everforest";
  base16 = "everforest-dark-medium"; # pkgs.base16-schemes, for stylix
  ghostty = "Everforest Dark Med"; # ghostty +list-themes
  btop = "everforest-dark-medium"; # btop's bundled themes
  nvim = "everforest"; # nixvim colorschemes.<name>
  nvimSettings = {
    background = "medium";
  };
  vscode = {
    extension = "sainnhe.everforest";
    theme = "Everforest Dark"; # workbench.colorTheme; its default contrast is medium
    # Not packaged in nixpkgs, so home/vscodium.nix fetches it from here.
    marketplace = {
      publisher = "sainnhe";
      name = "everforest";
      version = "0.3.0";
      hash = "sha256-nZirzVvM160ZTpBLTimL2X35sIGy5j2LQOok7a2Yc7U=";
    };
  };
  herdr = "gruvbox"; # herdr built-in base; colors below override it

  colors = {
    bgDim = "#232a2e";
    bg = "#2d353b";
    bg1 = "#343f44";
    bg2 = "#475258";
    grey = "#7a8478";
    fgDim = "#9da9a0";
    fg = "#d3c6aa";
    fgBright = "#e4dcc6";

    red = "#e67e80";
    orange = "#e69875";
    yellow = "#dbbc7f";
    green = "#a7c080";
    aqua = "#83c092";
    blue = "#7fbbb3";
    purple = "#d699b6";

    accent = "#a7c080"; # green: focus, active workspace
    accent2 = "#7fbbb3"; # blue: second stop of gradients
    accent3 = "#dbbc7f"; # yellow: matches, hover
  };
}
