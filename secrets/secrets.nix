# agenix whitelist: which keys can decrypt which secret.
# Run `agenix -e <name>.age` from this directory (or repo root via the bridge).
#
# Host keys are read from /etc/ssh/ssh_host_ed25519_key.pub on each machine.
# A reinstall generates a NEW host key, so after reinstalling a host you must
# update its line below and run `agenix --rekey`, otherwise that host can no
# longer decrypt anything and `nixos-rebuild switch` fails during activation.
#
# NOTE: mactheus has no host key here yet. Before using any secret on
# mactheus: ssh-keyscan -t ed25519 mactheus, add it below, then `agenix --rekey`.
#
# secrets/archive/ holds secrets for retired servers (borg passphrases kept in
# case old backup data is ever needed) — intentionally not listed here.
let
  # prometheus reinstalled 2026-10-09; key below is the post-reinstall one.
  prometheus = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKEV3neuzTdeClOG8is0ttcIAqjeeg38iRPTqb9GSXYb root@prometheus";
  karuppu = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILkRDFszaoQioHEQngCr0RAXmhYl+depj3dkZx/aSDQk root@karuppu";
  myUser = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIN1IVe3QU7hWvpOtNKsahORrB59ArqnX3jQ1xhL74YCE vks@tutamail.com";

  # Replacement user key, generated on prometheus 2026-10-12: the reinstall
  # took ~/.ssh/id_ed25519 (the myUser key) with it, leaving this machine with
  # no user identity to run `agenix -e` under. myUser stays listed because that
  # private key still lives on karuppu — it is the only thing that can decrypt
  # the pre-reinstall .age files and `agenix --rekey` them onto these keys.
  sidPrometheus = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIN1q4u+1cF7MIwgVQaddEGq+eVPmUrIhLUYAQmaINB2m sid@prometheus";

  allHosts = [
    prometheus
    karuppu
  ];

  # Listing sidPrometheus on an old secret changes nothing until that secret is
  # rekeyed; it means a later `agenix --rekey` from karuppu grants prometheus a
  # user identity on all of them instead of only the new ones.
  allUsers = [
    myUser
    sidPrometheus
  ];
in
{
  "surfshark-key.age".publicKeys = allHosts ++ allUsers;
  "borg.borgbase.age".publicKeys = allHosts ++ allUsers;
  "anthropic-key.age".publicKeys = allHosts ++ allUsers;

  # Env-format secret (DEEPSEEK_API_KEY=... per line) for Hermes, which has no
  # *_API_KEY_FILE support and merges environmentFiles into its .env.
  #
  # This replaces the old raw-value deepseek-key.age, now in archive/: nothing
  # read it. Its only consumer was HOWCOPY_DEEPSEEK_API_KEY_FILE in
  # home/zsh.nix, and howcopy is not installed on any host.
  "hermes-env.age".publicKeys = allHosts ++ allUsers;

  # borg.prometheus.age is encrypted to a retired key only (no current host or
  # user key is a recipient) and nothing in the flake references it. It is
  # listed so `agenix --rekey` notices it, but rekeying will fail until it can
  # be decrypted with the old key; otherwise regenerate the passphrase.
  "borg.prometheus.age".publicKeys = allHosts ++ allUsers;
}
