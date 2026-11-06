# Builds a `workstation.<name>` module whose only job is to put packages into
# environment.systemPackages behind an `enable` flag plus one toggle per app.
#
# `apps` is a function of the module arguments, so a row can reach `inputs` or
# `pkgs.stdenv` as well as `pkgs` (see modules/ai.nix). It returns rows of:
#
#   package      the derivation to install
#   default      whether the app is on once the suite is on (default true)
#   description  mkEnableOption text (defaults to the attribute name)
#
# Only for modules that set nothing but systemPackages; gaming.nix and
# browser.nix do more than that and stay hand-written.
{
  name,
  description,
  apps,
}:

# The module system injects `_module.args` entries (pkgs, inputs, ...) only for
# arguments a module names in its formals, so they are listed here rather than
# left to `...`; that is what lets `apps` reach them. A row needing something
# beyond these can be handled with lib.setFunctionArgs.
moduleArgs@{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  cfg = config.workstation.${name};
  rows = apps moduleArgs;
in
{
  options.workstation.${name} = {
    enable = lib.mkEnableOption description;
  }
  // lib.mapAttrs (
    attr: row:
    lib.mkEnableOption (row.description or attr)
    // {
      default = row.default or true;
    }
  ) rows;

  config = lib.mkIf cfg.enable {
    environment.systemPackages = lib.mapAttrsToList (_: row: row.package) (
      lib.filterAttrs (attr: _: cfg.${attr}) rows
    );
  };
}
