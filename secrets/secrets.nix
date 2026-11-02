# agenix whitelist: which keys can decrypt which secret.
# Run `agenix -e <name>.age` from this directory (or repo root via the bridge).
#
# Host keys are read from /etc/ssh/ssh_host_ed25519_key.pub on each machine.
# A reinstall generates a NEW host key, so after reinstalling a host you must
# update its line below and run `agenix --rekey`, otherwise that host can no
# longer decrypt anything and `nixos-rebuild switch` fails during activation.
#
# That is not a hypothetical: it already cost this repo three secrets. See the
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

  # potato (MacBookPro12,1). Its host key still carries the installer's
  # root@prometheus comment, but it is potato's own key, not prometheus's.
  # Only a recipient of deepseek-key so far: adding it to allHosts would mean
  # rekeying everything from prometheus.
  potato = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEHDD2jS+WbPRhaCBgJ4Nfb1Bet0LPU78l/z+C0D60a9 root@prometheus";

  # sid's user key on potato, so `agenix -e deepseek-key.age` works from here.
  sidPotato = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOWwmLQ7ams6qLx2SLF1NkWPKI7/rRZb4hYt/iOsiAqA sid@nixos";

  # karuppu (desktop/gaming) is installed from this repo but is NOT a
  # recipient yet, which is deliberate: its host key does not exist until
  # `nixos-install` has generated one, so it cannot be listed before the
  # first boot. Nothing in devices/desktop/karuppu references a secret, so
  # the install succeeds without it.
  #
  # To let karuppu decrypt these, after its first boot (INSTALL-KARUPPU.md §10):
  #   1. on karuppu:  cat /etc/ssh/ssh_host_ed25519_key.pub
  #   2. paste it as `karuppu = "ssh-ed25519 ... root@karuppu";` above
  #   3. add karuppu to allHosts below
  #   4. from secrets/ on a machine that can already decrypt: agenix --rekey
  #   5. commit the re-encrypted .age files -- they all change
  # Only then reference age.secrets.* in karuppu's device file.

  # Kept as lists: adding a machine should be a line here, not a rewrite of
  # every entry below.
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

  # Raw DeepSeek key for howcopy, read via HOWCOPY_DEEPSEEK_API_KEY_FILE
  # (home/zsh.nix exports the path when /run/agenix/deepseek-key exists).
  "deepseek-key.age".publicKeys =
    allHosts
    ++ allUsers
    ++ [
      potato
      sidPotato
    ];
}
