# zellij 0.46.1 ahead of nixpkgs (unstable and master both stop at 0.46.0).
#
# The source is pinned with tack (.tack/pins.toml -> pins.lock.json); the
# build itself is nixpkgs' own zellij-unwrapped with only version, src and the
# cargo vendor hash swapped, then fed back through nixpkgs' zellij wrapper.
#
# Retires itself: once pkgs.zellij reaches `version`, this returns plain
# pkgs.zellij and the tack pin / hash below become dead weight to delete.
#
# Bump: edit the tag in .tack/pins.toml, `tack update zellij-src`, set
# `version` below, set the cargoDeps hash to lib.fakeHash, build, paste the `got:` hash.
{
  pkgs,
  tack ? import ./.tack { },
}:
let
  inherit (pkgs) lib;
  version = "0.46.1";

  zellij-unwrapped = pkgs.zellij-unwrapped.overrideAttrs (old: rec {
    inherit version;
    # A `type = "fetch"` tack pin resolves to a store-path string, not an
    # attrset; that is all `src` needs.
    src = tack.zellij-src;
    cargoDeps = pkgs.rustPlatform.fetchCargoVendor {
      inherit src;
      name = "zellij-unwrapped-${version}"; # fetchCargoVendor appends -vendor
      hash = "sha256-qkXg4Vt+x3r1zka5htPtlO28B6bh+oiKGsinCdBASFA=";
    };
    # 0.46 pulls in aws-lc-sys, and nixpkgs' cargoSetupHook exports
    # AWS_LC_SYS_USE_SYSTEM=1, so a system aws-lc must be present (found via
    # pkg-config, already in nativeBuildInputs).  0.45.x had no aws-lc-sys.
    buildInputs = old.buildInputs ++ [ pkgs.aws-lc ];

    # 0.46 adds `zellij terminal`, a built-in GUI window (winit + glutin/EGL).
    # winit dlopen()s its windowing libraries by soname at runtime instead of
    # linking them, so they never land in NEEDED/RPATH and on NixOS the window
    # dies with "The wayland library could not be loaded". Append them to the
    # RPATH after fixupPhase's --shrink-rpath, which would otherwise drop them
    # again. EGL comes from libglvnd, which finds mesa via /run/opengl-driver.
    postFixup = (old.postFixup or "") + ''
      patchelf --add-rpath ${
        lib.makeLibraryPath (
          with pkgs;
          [
            wayland
            libxkbcommon
            libGL
            fontconfig
            libx11
            libxcb
            libxcursor
            libxi
            libxrender
          ]
        )
      } $out/bin/zellij
    '';
  });
in
if lib.versionAtLeast pkgs.zellij.version version then
  pkgs.zellij
else
  pkgs.zellij.override { inherit zellij-unwrapped; }
