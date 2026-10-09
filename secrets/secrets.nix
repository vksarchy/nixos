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

  allHosts = [
    prometheus
    karuppu
  ];
in
{
  "surfshark-key.age".publicKeys = allHosts ++ [ myUser ];
  "borg.borgbase.age".publicKeys = allHosts ++ [ myUser ];
  "anthropic-key.age".publicKeys = allHosts ++ [ myUser ];
  "deepseek-key.age".publicKeys = allHosts ++ [ myUser ];

  # borg.prometheus.age is encrypted to a retired key only (no current host or
  # user key is a recipient) and nothing in the flake references it. It is
  # listed so `agenix --rekey` notices it, but rekeying will fail until it can
  # be decrypted with the old key; otherwise regenerate the passphrase.
  "borg.prometheus.age".publicKeys = allHosts ++ [ myUser ];
}
