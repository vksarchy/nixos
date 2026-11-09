{
  pkgs,
  lib,
  osConfig,
  ...
}:
let
  # Chromium is the default browser, but potato turns it off
  # (modules/browser.nix: "heavy on a Broadwell laptop"), so point the web
  # handlers at whichever browser the host actually installs.
  browser = osConfig.workstation.browser;
  browserDesktop =
    if browser.enable && browser.chromium then "chromium-browser.desktop" else "firefox.desktop";

  imageTypes = [
    "image/jpeg"
    "image/png"
    "image/gif"
    "image/webp"
    "image/bmp"
    "image/tiff"
  ];
in
{
  home.packages = [ pkgs.feh ];

  # nixpkgs' feh ships no .desktop file, so xdg-open has nothing to hand
  # "feh.desktop" to without this. --start-at opens the clicked image but
  # lets you page through the rest of its directory.
  xdg.desktopEntries.feh = {
    name = "feh";
    genericName = "Image Viewer";
    exec = "${lib.getExe pkgs.feh} --scale-down --auto-zoom --start-at %f";
    terminal = false;
    categories = [
      "Graphics"
      "Viewer"
    ];
    mimeType = imageTypes;
    noDisplay = true;
  };

  # Taking over mimeapps.list means home-manager now owns the whole file, so
  # the associations the browser and Claude Code had written into it by hand
  # are restated here; otherwise they would only survive in
  # mimeapps.list.backup.
  xdg.mimeApps = {
    enable = true;
    defaultApplications =
      lib.genAttrs imageTypes (_: "feh.desktop")
      // lib.genAttrs [
        "x-scheme-handler/http"
        "x-scheme-handler/https"
        "x-scheme-handler/chrome"
        "text/html"
        "application/x-extension-htm"
        "application/x-extension-html"
        "application/x-extension-shtml"
        "application/xhtml+xml"
        "application/x-extension-xhtml"
        "application/x-extension-xht"
      ] (_: browserDesktop)
      // {
        "x-scheme-handler/claude-cli" = "claude-code-url-handler.desktop";
      };
  };
}
