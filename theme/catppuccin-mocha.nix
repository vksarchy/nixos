# Catppuccin Mocha — the darkest Catppuccin flavour, pastel accents on a
# purple-tinged charcoal base.
{
  name = "Catppuccin Mocha";
  base16 = "catppuccin-mocha"; # pkgs.base16-schemes, for stylix
  ghostty = "Catppuccin Mocha"; # ghostty +list-themes
  btop = "catppuccin_mocha"; # not bundled with btop; defined in home/common.nix
  nvim = "catppuccin"; # nixvim colorschemes.<name>
  nvimSettings = {
    flavour = "mocha";
  };
  vscode = {
    extension = "catppuccin.catppuccin-vsc"; # pkgs.vscode-extensions.<publisher>.<name>
    theme = "Catppuccin Mocha"; # workbench.colorTheme
  };
  herdr = "catppuccin"; # herdr built-in base; colors below override it

  colors = {
    bgDim = "#181825"; # mantle
    bg = "#1e1e2e"; # base
    bg1 = "#313244"; # surface0
    bg2 = "#45475a"; # surface1
    grey = "#6c7086"; # overlay0
    fgDim = "#bac2de"; # subtext1
    fg = "#cdd6f4"; # text
    fgBright = "#f5e0dc"; # rosewater

    red = "#f38ba8";
    orange = "#fab387"; # peach
    yellow = "#f9e2af";
    green = "#a6e3a1";
    aqua = "#94e2d5"; # teal
    blue = "#89b4fa";
    purple = "#cba6f7"; # mauve

    accent = "#cba6f7"; # mauve: focus, active workspace
    accent2 = "#89b4fa"; # blue: second stop of gradients
    accent3 = "#a6e3a1"; # green: matches, hover
  };
}
