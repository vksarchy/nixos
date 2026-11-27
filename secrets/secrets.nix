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
# secrets/archive/ holds secrets for retired servers — intentionally not listed
# here.
let
  # prometheus and potato were dropped 2026-11-27, and their keys with them.
  # surfshark-key, hermes-env and deepseek-key were encrypted only to those
  # machines, so no remaining identity can decrypt them; they now sit in
  # archive/ (see git history for the old recipient list). A host that needs
  # one gets a fresh secret, not a rekey.

  tomato = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIM6OTmbfqkCNaxfb2bX0rDPEQ6vYGdAsa/60ZC/Y28Go root@tomato";

  # sid's user key on tomato, so `agenix -e` works from this machine.
  sidTomato = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAII8eaazhPoY34HVW5kRjpkXPiz267oRcBVkyJ0OFdRL5 sid@tomato";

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
  #   4. from secrets/ on tomato: agenix --rekey
  #   5. commit the re-encrypted .age files -- they all change
  # Only then reference age.secrets.* in karuppu's device file.

  # Kept as lists: adding a machine should be a line here, not a rewrite of
  # every entry below.
  allHosts = [
    tomato
  ];

  # Every recipient here lives on tomato, which means a reinstall or a dead
  # disk takes the ability to decrypt all of it -- exactly how the archived
  # secrets were lost. Worth adding an identity that is not tied to one
  # machine -- a passphrase-protected age key kept in a password manager, or
  # age-plugin-yubikey -- before that happens again.
  allUsers = [
    sidTomato
  ];
in
{
  # Env-format secret (DEEPSEEK_API_KEY=... per line) for Hermes, which has no
  # *_API_KEY_FILE support and merges environmentFiles into its .env.
  # Same recipients it was encrypted to (tomato, sidTomato), so no rekey.
  "hermes-env-tomato.age".publicKeys = allHosts ++ allUsers;
}
