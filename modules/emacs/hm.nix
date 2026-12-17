{
  config,
  lib,
  pkgs,
  osConfig,
  ...
}:
let
  cfg = osConfig.workstation.emacs;

  doomSrc = pkgs.fetchgit {
    url = "https://github.com/doomemacs/doomemacs";
    rev = "bcfc0db7e71f99bfcebf05cab1cf2934bb5a334c";
    sha256 = "sha256-NsjmyVAQPwYXqtBM3vw+XnW9DMoCWOhGI5ALXeEF7aA=";
    fetchSubmodules = true;
  };

  # X11/GTK3 build, not emacs-pgtk: karuppu also runs qtile (X11), where PGTK
  # is unsupported (broken keyboard input, crashes on large selections).  This
  # build still runs fine on niri through xwayland-satellite.
  emacsBase = pkgs.emacs;

  # Base emacs with tree-sitter grammars
  emacsPkg = emacsBase.pkgs.withPackages (epkgs: [
    epkgs.treesit-grammars.with-all-grammars
  ]);

  # Wrapped emacs so straight.el builds (vterm, etc.) can find glib headers.
  # On NixOS, home.packages installs into the user profile, but that doesn't
  # automatically add .dev headers to the cc wrapper's search path.  Setting
  # NIX_CFLAGS_COMPILE and PKG_CONFIG_PATH on the wrapped binary means any
  # compiler spawned by emacs (via cmake + cc) will find glib.h.
  # glibconfig.h lives in the main glib output (not .dev) on NixOS.
  glibconfigInc = "${pkgs.glib.out}/lib/glib-2.0/include";

  emacsWrapped = pkgs.symlinkJoin {
    name = "emacs-wrapped";
    paths = [ emacsPkg ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/emacs \
        --set NIX_CFLAGS_COMPILE_x86_64_unknown_linux_gnu "-I${pkgs.glib.dev}/include/glib-2.0 -I${glibconfigInc}" \
        --set PKG_CONFIG_PATH "${pkgs.glib.dev}/lib/pkgconfig"
    '';
  };

  # Doom keys its byte-compiled packages and generated profile init to the
  # exact Emacs version (.local/straight/build-<ver>/, .local/etc/@/init.<ver>.el).
  # So an Emacs bump from nixpkgs silently invalidates the entire cache and
  # every startup dies with "Doom hasn't been initialized yet; did you remember
  # to run 'doom sync'?".  Stamp the Emacs version and the pinned Doom rev, and
  # re-sync whenever either one moves.
  doomStamp = "emacs=${emacsBase.version} doom=${doomSrc.rev}";

  # `doom sync` shells out while it works: git to clone/update straight repos,
  # and the cc/cmake stack to build native modules like vterm.  Activation runs
  # with a minimal PATH, so hand it an explicit toolchain rather than relying on
  # whatever the switching session happens to have.
  doomSyncPath = lib.makeBinPath [
    emacsWrapped
    pkgs.git
    pkgs.stdenv.cc
    pkgs.pkg-config
    pkgs.cmake
    pkgs.gnumake
    pkgs.libtool
    pkgs.ripgrep
    pkgs.fd
    pkgs.coreutils
  ];
in
lib.mkIf cfg.enable {
  home.packages = with pkgs; [
    emacsWrapped
    ripgrep
    fd
    git
    libvterm
    cmake
    gnumake
    glib.dev
    libtool
    symbola # Emacs fallback font; without it unrenderable glyphs can hang/crash Emacs
    nerd-fonts.symbols-only # "Symbols Nerd Font Mono"; required for Doom's icons
    nerd-fonts.sauce-code-pro
    nerd-fonts.geist-mono
    alegreya
    languagetool
    (aspellWithDicts (d: with d; [ en ]))
    shellcheck
    sqlite
    graphviz
    nil
  ];

  # Run emacs as a daemon: frames open instantly via emacsclient instead
  # of paying the full ~2.5s Doom startup on every launch.
  services.emacs = {
    enable = true;
    package = emacsWrapped;
    client.enable = true;
    startWithUserSession = "graphical";
  };

  # Puts `doom` itself on PATH, so the CLI is usable without the full
  # ~/.config/emacs/bin prefix.
  home.sessionPath = [ "${config.home.homeDirectory}/.config/emacs/bin" ];

  home.activation.copyDoomEmacs = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    DOOM_DIR="$HOME/.config/emacs"
    STAMP="$DOOM_DIR/.local/.nix-doom-stamp"
    WANT="${doomStamp}"
    HAVE=""
    if [ -r "$STAMP" ]; then
      HAVE="$(cat "$STAMP")"
    fi

    if [ ! -f "$DOOM_DIR/bin/doom" ]; then
      echo "Installing Doom Emacs framework to $DOOM_DIR ..."
      mkdir -p "$DOOM_DIR"
      cp -r ${doomSrc}/. "$DOOM_DIR/"
      chmod -R u+w "$DOOM_DIR"
      echo "Doom Emacs framework installed."
    elif [ -n "$HAVE" ] && [ "''${HAVE#*doom=}" != "${doomSrc.rev}" ]; then
      # Pinned Doom rev moved.  Replace the framework but keep .local, which
      # holds the cloned repos and built packages, so the sync stays
      # incremental instead of re-downloading everything.
      echo "Updating Doom Emacs framework to ${doomSrc.rev} ..."
      find "$DOOM_DIR" -mindepth 1 -maxdepth 1 ! -name .local -exec rm -rf {} +
      cp -r ${doomSrc}/. "$DOOM_DIR/"
      chmod -R u+w "$DOOM_DIR"
    fi

    if [ "$HAVE" != "$WANT" ]; then
      # A sync that dies partway (dropped network, interrupted switch) can
      # leave straight.el as a bare stub: `git init` ran and some objects were
      # fetched, but no worktree was ever checked out.  Doom's bootstrap only
      # tests whether that directory exists before deciding to clone, so the
      # stub makes every later sync fail with
      #   Cannot open load file ... /straight/repos/straight.el/straight.el
      # and because a failed sync writes no stamp, the switch retries forever
      # without ever clearing it.  Drop the checkout whenever its entry point
      # is missing, so the bootstrap clones again from scratch.
      STRAIGHT_REPO="$DOOM_DIR/.local/straight/repos/straight.el"
      if [ -d "$STRAIGHT_REPO" ] && [ ! -f "$STRAIGHT_REPO/straight.el" ]; then
        echo "Doom: clearing incomplete straight.el checkout to re-bootstrap ..."
        rm -rf "$STRAIGHT_REPO"
      fi

      echo "Doom: syncing for [$WANT] (was: [''${HAVE:-none}]) ..."
      # --force auto-accepts the "Emacs version changed, rebuild?" prompt, which
      # activation has no tty to answer.  -U keeps this deterministic: rebuild
      # against the new Emacs, but never silently update packages on a switch.
      if PATH="${doomSyncPath}:$PATH" "$DOOM_DIR/bin/doom" sync --force -U; then
        # `doom sync` byte-compiles vterm.el but never builds its native
        # module; emacs-libvterm defers that to the first `require`, which asks
        # "compile it now?".  That is answerable in a frame but an unanswerable
        # hang in the daemon, and the build dir is keyed to the Emacs version,
        # so every bump drops the .so and re-arms the trap.  Build it here
        # instead, headless, with the toolchain the sync just used.  The cmake
        # flag mirrors vterm-module-cmake-args in dotfiles/doom/config.el
        # (vendored libvterm -- the system one has transitive deps that break
        # the build); keep the two in step.
        VTERM_DIR="$DOOM_DIR/.local/straight/build-${emacsBase.version}/vterm"
        if [ -d "$VTERM_DIR" ] && [ ! -f "$VTERM_DIR/vterm-module.so" ]; then
          echo "Doom: building vterm native module ..."
          if ! PATH="${doomSyncPath}:$PATH" ${emacsWrapped}/bin/emacs --batch --eval \
            "(progn (add-to-list 'load-path \"$VTERM_DIR\") (setq vterm-always-compile-module t vterm-module-cmake-args \"-DUSE_SYSTEM_LIBVTERM=Off\") (require 'vterm))"
          then
            # Not fatal: the interactive prompt is still there as a fallback.
            echo "WARNING: vterm module build failed; 'M-x vterm' will offer to compile it."
          fi
        fi

        mkdir -p "$(dirname "$STAMP")"
        echo "$WANT" > "$STAMP"
        # The running daemon still holds the pre-sync state.  Only restarts it
        # if it is already up; does nothing on a headless switch.
        systemctl --user try-restart emacs.service 2>/dev/null || true
      else
        # Never fail the switch over this -- warn loudly and let the rest of
        # activation finish.  No stamp is written, so the next switch retries.
        echo "WARNING: 'doom sync' failed.  Emacs will not start until you run:"
        echo "  $DOOM_DIR/bin/doom sync"
      fi
    fi
  '';

  home.file.".config/doom".source =
    config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/nixos/dotfiles/doom";
}
