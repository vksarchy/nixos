# agenix whitelist: which keys can decrypt which secret.
# Run `agenix -e <name>.age` from this directory (or repo root via the bridge).
#
# Host keys are read from /etc/ssh/ssh_host_ed25519_key.pub on each machine.
# A reinstall generates a NEW host key, so after reinstalling a host you must
# update its line below and run `agenix --rekey`, otherwise that host can no
# longer decrypt anything and `nixos-rebuild switch` fails during activation.
#
# That is not a hypothetical: it already cost this repo two secrets. See the
# note on allUsers below before adding another.
#
# secrets/archive/ holds secrets for retired servers (borg passphrases kept in
# case old backup data is ever needed) — intentionally not listed here.
let
  # prometheus reinstalled 2026-10-09; key below is the post-reinstall one.
  prometheus = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKEV3neuzTdeClOG8is0ttcIAqjeeg38iRPTqb9GSXYb root@prometheus";

  # Generated on prometheus 2026-10-12, after the reinstall took the previous
  # user key with it. This is the identity `agenix -e` runs under here.
  sidPrometheus = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIN1q4u+1cF7MIwgVQaddEGq+eVPmUrIhLUYAQmaINB2m sid@prometheus";

  # One host, but kept as lists: adding a machine should be a line here, not a
  # rewrite of every entry below.
  allHosts = [
    prometheus
  ];

  # Every recipient here lives on prometheus, which means a reinstall or a dead
  # disk takes the ability to decrypt all of it. Worth adding an identity that
  # is not tied to this machine -- a passphrase-protected age key kept in a
  # password manager, or age-plugin-yubikey -- before that matters.
  allUsers = [
    sidPrometheus
  ];
in
{
  "surfshark-key.age".publicKeys = allHosts ++ allUsers;

  # Env-format secret (DEEPSEEK_API_KEY=... per line) for Hermes, which has no
  # *_API_KEY_FILE support and merges environmentFiles into its .env.
  "hermes-env.age".publicKeys = allHosts ++ allUsers;

  # Encrypted to a retired key only: no current host or user key is a
  # recipient, nothing in the flake references it, and it cannot be rekeyed
  # because it cannot be decrypted. Kept purely in case the old key turns up;
  # regenerate the passphrase instead if borg is ever pointed at that repo.
  "borg.prometheus.age".publicKeys = allHosts ++ allUsers;
}
