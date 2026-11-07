# The one switch for the desktop colour theme. Every themed program (GTK/Qt via
# stylix, ghostty, fuzzel, niri borders, noctalia, nvim, btop, zathura, herdr)
# reads from what this file returns, so changing `active` and rebuilding re-colours
# all of them together.
#
# Themes available (zathura.nix is a helper, not a theme):
#   "gruvbox-material"  warm grey, cream text, green/yellow/orange accents
#   "tokyo-night"       the previous dark blue theme
#   "tokyo-night-storm" the same theme on a lighter slate-blue background
#   "oxocarbon"         neutral near-black, bright blue/green/purple accents
#
# Noctalia keeps its palette choice in its own runtime state, so after a
# rebuild that changes the theme, also run (with the theme's display name):
#   noctalia msg color-scheme-set custom "Tokyo Night Storm"
let
  active = "oxocarbon";
in
import (./. + "/${active}.nix")
