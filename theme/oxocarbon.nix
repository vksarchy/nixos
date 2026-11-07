# Oxocarbon (dark): IBM Carbon's neutral near-black with bright blue, green and
# purple accents. Matches noctalia's community palette of the same name, except
# for the warm colours: Oxocarbon has no real yellow or orange, so those two are
# borrowed from IBM Carbon to keep warnings distinct from the blues.
{
  name = "Oxocarbon";
  base16 = "oxocarbon-dark"; # pkgs.base16-schemes, for stylix
  # Not ghostty's bundled "Oxocarbon": that one swaps the ANSI colours around
  # (its red is cyan, its green is blue), so errors would show up teal. `theme`
  # also takes a file path, so this writes a corrected palette instead.
  ghostty = builtins.toFile "oxocarbon-ghostty" ''
    palette = 0=#262626
    palette = 1=#ee5396
    palette = 2=#42be65
    palette = 3=#f1c21b
    palette = 4=#33b1ff
    palette = 5=#ff7eb6
    palette = 6=#3ddbd9
    palette = 7=#dde1e6
    palette = 8=#6f6f6f
    palette = 9=#ee5396
    palette = 10=#42be65
    palette = 11=#f1c21b
    palette = 12=#33b1ff
    palette = 13=#ff7eb6
    palette = 14=#3ddbd9
    palette = 15=#ffffff
    background = #161616
    foreground = #f2f4f8
    cursor-color = #f2f4f8
    cursor-text = #161616
    selection-background = #393939
    selection-foreground = #f2f4f8
  '';
  btop = "TTY"; # btop bundles no Oxocarbon; TTY follows the terminal's colours
  nvim = "oxocarbon"; # nixvim colorschemes.<name>
  herdr = "tokyo-night"; # herdr has no Oxocarbon base; colors below override it

  colors = {
    bgDim = "#000000";
    bg = "#161616";
    bg1 = "#262626";
    bg2 = "#393939";
    grey = "#6f6f6f";
    fgDim = "#dde1e6";
    fg = "#f2f4f8";
    fgBright = "#ffffff";

    red = "#ee5396";
    orange = "#ff832b";
    yellow = "#f1c21b";
    green = "#42be65";
    aqua = "#3ddbd9";
    blue = "#33b1ff";
    purple = "#be95ff";

    accent = "#33b1ff";
    accent2 = "#be95ff";
    accent3 = "#42be65";
  };
}
