# Overlays

How this repo uses **overlays** to change packages, and how to add a new
one (for example, pinning a package to a newer version than the flake's
nixpkgs has).

## What an overlay is

Nixpkgs is one big attribute set called `pkgs`: `pkgs.openttd`,
`pkgs.firefox`, `pkgs.lib`, and so on. An **overlay** is a function that
receives the package set and returns the attributes to add or replace:

```nix
final: prev: { ... }
```

- `prev` is the package set *before* this overlay. Use it to reach the
  original package, e.g. `prev.openttd`.
- `final` is the package set *after* all overlays. Use it when you need
  something that other overlays may also change, e.g. `final.stdenv`.
- The returned attrset is merged into `pkgs`. Any name you return replaces
  the old one everywhere: `environment.systemPackages`, `callPackage`,
  dependencies of other packages, and Home Manager (we set
  `useGlobalPkgs = true`, so HM uses the same `pkgs`).

So an overlay changes a package for the whole system in one place, instead
of editing each file that uses it.

## How it is wired here

- `overlays/default.nix` is a list of overlays, applied in order.
- `flake.nix` adds that list to every workstation in `mkWorkstation`:

  ```nix
  { nixpkgs.overlays = import ./overlays; }
  ```

- Flakes only see git-tracked files. A new overlay file must be added to
  git (`git add -N overlays/<file>.nix` is enough) before `nix` can read it.

## Example: `overlays/openttd.nix`

nixpkgs-unstable (the flake input) ships OpenTTD 15.3. nixpkgs master has
16.0. This overlay takes only `openttd` from a pinned master snapshot:

```nix
final: prev:
let
  rev = "2640e95b583beb8babc526d6acbfe734629e4030";
  src = builtins.fetchTarball {
    url = "https://github.com/NixOS/nixpkgs/archive/${rev}.tar.gz";
    sha256 = "130njwkrh3fdz4v3zs3pm1pdf9h0pdy90nzy1h0agrx61i91ad1h";
  };
  pkgsMaster = import src {
    system = final.stdenv.hostPlatform.system;
    config = final.config;
  };
in
{
  openttd = pkgsMaster.openttd;
}
```

Points to notice:

- `builtins.fetchTarball` downloads a nixpkgs snapshot by git rev. The
  `sha256` must match the tarball. Pinning a rev keeps builds reproducible.
- `import src { ... }` builds a second package set from that snapshot.
  Pass the same `system` and `config` so the package fits the host.
- Only `openttd` is taken from the snapshot. Everything else stays on
  nixpkgs-unstable.

## Adding a new overlay (recipe)

1. Find the package version you want in nixpkgs master (or any rev):
   ```sh
   nix eval --raw 'github:nixos/nixpkgs/master#<pkg>.version'
   ```
2. Get the rev you want (a commit on `github.com/NixOS/nixpkgs`) and its
   hash:
   ```sh
   nix-prefetch-url --unpack https://github.com/NixOS/nixpkgs/archive/<rev>.tar.gz
   ```
3. Create `overlays/<pkg>.nix` with the template above, changing the
   package name, rev and sha256.
4. Add it to `overlays/default.nix`:
   ```nix
   [
     (import ./openttd.nix)
     (import ./<pkg>.nix)
   ]
   ```
5. `git add -N overlays/<pkg>.nix`, then check it evaluates:
   ```sh
   nix eval --raw '.#nixosConfigurations.karuppu.pkgs.<pkg>.version'
   ```
6. Build and switch:
   ```sh
   sudo nixos-rebuild switch --flake .#<host>
   ```

## Other ways to change a package (for reference)

- `pkgs.<name>.overrideAttrs (old: { ... })`: tweak one derivation
  (patches, flags, src). Good for small changes, inline where it's used.
- `pkgs.callPackage ./file.nix { }`: a package defined in this repo (see
  `pkgs/`).
- `nix flake update nixpkgs-unstable`: bumps the whole nixpkgs input. Moves
  everything, so it is a bigger change than an overlay.

## Removing an overlay

When nixpkgs-unstable has the version you want, delete the overlay file,
remove its line from `overlays/default.nix`, and rebuild.
