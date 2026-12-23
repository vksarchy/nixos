# Pin openttd to 16.x from nixpkgs master while nixpkgs-unstable (the flake
# input) still ships 15.3. Remove this overlay once nixpkgs-unstable has 16.x.
#
# Pinned rev: 2640e95b583beb8babc526d6acbfe734629e4030 (openttd 16.0).
final: prev:
let
  rev = "2640e95b583beb8babc526d6acbfe734629e4030";
  src = builtins.fetchTarball {
    url = "https://github.com/NixOS/nixpkgs/archive/${rev}.tar.gz";
    sha256 = "130njwkrh3fdz4v3zs3pm1pdf9h0pdy90nzy1h0agrx61i91ad1h";
  };
  # Same platform and config as the system being built, so the package
  # matches the rest of the system.
  pkgsMaster = import src {
    system = final.stdenv.hostPlatform.system;
    config = final.config;
  };
in
{
  openttd = pkgsMaster.openttd;
}
