# Colour block for config/zathura/zathurarc, built from a theme (theme/default.nix).
# Used by home/common.nix and home/minimal.nix.
theme:
let
  c = theme.colors;
in
''

  # --- colours: ${theme.name} (generated from theme/) ---
  set recolor-lightcolor "${c.bg}"
  set recolor-darkcolor "${c.fg}"
  set default-bg "${c.bg}"
  set default-fg "${c.fg}"
  set statusbar-bg "${c.bg1}"
  set statusbar-fg "${c.fg}"
  set inputbar-bg "${c.bg1}"
  set inputbar-fg "${c.fg}"
  set notification-bg "${c.bg}"
  set notification-fg "${c.fg}"
  set notification-error-bg "${c.bg}"
  set notification-error-fg "${c.red}"
  set notification-warning-bg "${c.bg}"
  set notification-warning-fg "${c.yellow}"
  set completion-bg "${c.bg1}"
  set completion-fg "${c.fg}"
  set completion-highlight-bg "${c.bg2}"
  set completion-highlight-fg "${c.fgBright}"
  set completion-group-bg "${c.bg1}"
  set completion-group-fg "${c.fgDim}"
  set highlight-color "${c.bg2}"
  set highlight-active-color "${c.accent}"
  set highlight-fg "${c.fgBright}"
  set index-bg "${c.bg}"
  set index-fg "${c.fg}"
  set index-active-bg "${c.bg2}"
  set index-active-fg "${c.fgBright}"
''
