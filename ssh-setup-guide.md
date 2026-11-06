# SSH between potato and tomato

How the two machines were connected, how to test the connection, and how to
send and receive files in both directions.

Tested between these two machines on 2026-11-06: logging in both ways, `scp` for
files in all four directions, `scp -r` in all but getting a folder while at tomato,
and `rsync` sending both ways. The paths in the examples are placeholders. Not
run: `rsync` getting files, `sftp`'s `get` and `put`, and the troubleshooting fixes.

---

## Quick reference

Replace the addresses if they have changed ([how to find them](#finding-the-addresses)).

| Machine | User | Address at the time of writing |
|---|---|---|
| potato | `sid` | `10.156.70.113` |
| tomato | `sid` | `10.156.70.71` |

Pick the row that matches the keyboard you are at:

| You are at | You want to | Command |
|---|---|---|
| potato | send a file to tomato | `scp ~/file.txt sid@10.156.70.71:~/Downloads/` |
| potato | get a file from tomato | `scp sid@10.156.70.71:~/file.txt ~/Downloads/` |
| tomato | send a file to potato | `scp ~/file.txt sid@10.156.70.113:~/Downloads/` |
| tomato | get a file from potato | `scp sid@10.156.70.113:~/file.txt ~/Downloads/` |

The rule behind all four: **`scp <from> <to>`**. The side that has `sid@address:`
in front of it is the other machine.

Add `-r` to `scp` for folders.

---

## How it works

SSH lets one machine log in to another over the network. Your config turns off
password logins, so a machine can only get in if it has a **key** the other
machine trusts.

A key comes in two halves:

- **Private key** (`~/.ssh/id_ed25519`): stays on its own machine. Never copy it
  or share it.
- **Public key** (`~/.ssh/id_ed25519.pub`): safe to share. Putting it in another
  machine's `~/.ssh/authorized_keys` tells that machine "let the holder of the
  matching private key log in as me".

So each direction needs its own step. Potato trusting tomato says nothing about
tomato trusting potato.

```
potato's public key  -->  tomato's ~/.ssh/authorized_keys  =  potato can log in to tomato
tomato's public key  -->  potato's ~/.ssh/authorized_keys  =  tomato can log in to potato
```

---

## What was set up

### Already in your NixOS config

`modules/ssh.nix` applies to both machines, and it:

- runs the SSH server on port 22 and opens that port in the firewall
- turns off password logins, so keys are the only way in
- blocks logging in as root, and only allows the user `sid`
- trusts one key, labelled `vks@tutamail.com`

Neither machine's own key was on that list, which is why the first attempt from
potato failed with `Permission denied (publickey)`.

### Step 1: let potato log in to tomato

Potato already had a key, so its public half was added to tomato. Run on tomato:

```bash
mkdir -p ~/.ssh && chmod 700 ~/.ssh
echo 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOWwmLQ7ams6qLx2SLF1NkWPKI7/rRZb4hYt/iOsiAqA sid@nixos' >> ~/.ssh/authorized_keys
chmod 600 ~/.ssh/authorized_keys
```

The `chmod` lines matter: SSH ignores these files if other users can change them.

### Step 2: let tomato log in to potato

Tomato had no key, so one was created there and its public half added to potato.
Run from potato, which could already reach tomato by then:

```bash
ssh sid@10.156.70.71 'ssh-keygen -q -t ed25519 -N "" -C sid@tomato -f ~/.ssh/id_ed25519; cat ~/.ssh/id_ed25519.pub' >> ~/.ssh/authorized_keys
chmod 600 ~/.ssh/authorized_keys
```

What the `ssh-keygen` options mean:

| Option | Meaning |
|---|---|
| `-t ed25519` | The type of key |
| `-N ""` | No passphrase, so it never prompts |
| `-C sid@tomato` | A label, to tell the key apart later |
| `-f ~/.ssh/id_ed25519` | Where to save it |
| `-q` | Quiet |

Don't run that `ssh-keygen` line again while the key exists. Check first with
`ls ~/.ssh/id_ed25519`.

### What changed on each machine

| Machine | File | Change |
|---|---|---|
| potato | `~/.ssh/authorized_keys` | Created, holding tomato's public key |
| potato | `~/.ssh/known_hosts` | Remembers tomato's identity |
| tomato | `~/.ssh/authorized_keys` | Holds potato's public key |
| tomato | `~/.ssh/id_ed25519` and `.pub` | New key pair |
| tomato | `~/.ssh/known_hosts` | Remembers potato's identity |

None of this is in the Nix config. See [Limits of this setup](#limits-of-this-setup).

---

## Trying it out

From potato:

```bash
ssh sid@10.156.70.71 hostname     # should print: tomato
```

From tomato:

```bash
ssh sid@10.156.70.113 hostname    # should print: potato
```

The first connection to a new address asks:

```
Are you sure you want to continue connecting (yes/no/[fingerprint])?
```

Type `yes`. SSH is asking you to confirm this is the right machine, and it
remembers the answer.

---

## Keywords

| Command | What it's for |
|---|---|
| `ssh` | Log in to the other machine, or run one command on it |
| `scp` | Copy files and folders, in one go |
| `rsync` | Copy large folders; can resume and skips what's already there |
| `sftp` | Browse the other machine and pick files interactively |
| `ip -4 -br addr` | Show this machine's address |
| `hostname` | Show which machine you're on |
| `exit` | Leave an SSH session |
| `df -h /` | Show free disk space |
| `ssh-keygen` | Create a key, or remove an old identity with `-R` |

---

## Logging in

From potato to tomato (swap the address to go the other way):

```bash
ssh sid@10.156.70.71
```

Your prompt changes to `sid@tomato`, and everything you type now runs on tomato.
Run `exit` to come back. If you're unsure where you are, run `hostname`.

To run a single command without staying logged in:

```bash
ssh sid@10.156.70.71 'df -h /'
ssh sid@10.156.70.71 'ls ~/Downloads'
```

---

## Sending and receiving files

The examples below show both directions from each machine.

### From potato

```bash
# Send a file to tomato
scp ~/Documents/notes.txt sid@10.156.70.71:~/Downloads/

# Send a folder to tomato
scp -r ~/Pictures/Holiday sid@10.156.70.71:~/Pictures/

# Get a file from tomato
scp sid@10.156.70.71:~/Documents/report.pdf ~/Downloads/

# Get a folder from tomato
scp -r sid@10.156.70.71:~/Pictures/Holiday ~/Pictures/
```

### From tomato

```bash
# Send a file to potato
scp ~/Documents/notes.txt sid@10.156.70.113:~/Downloads/

# Send a folder to potato
scp -r ~/Pictures/Holiday sid@10.156.70.113:~/Pictures/

# Get a file from potato
scp sid@10.156.70.113:~/Documents/report.pdf ~/Downloads/

# Get a folder from potato
scp -r sid@10.156.70.113:~/Pictures/Holiday ~/Pictures/
```

### Large folders: use rsync

`scp` starts over if the connection drops. `rsync` picks up where it stopped, and
skips anything already copied, so you can run the same command again. Both
machines have it installed.

```bash
# On potato: send to tomato
rsync -avP ~/Videos/Show sid@10.156.70.71:~/Videos/

# On potato: get from tomato
rsync -avP sid@10.156.70.71:~/Videos/Show ~/Videos/

# On tomato: send to potato
rsync -avP ~/Videos/Show sid@10.156.70.113:~/Videos/

# On tomato: get from potato
rsync -avP sid@10.156.70.113:~/Videos/Show ~/Videos/
```

| Option | Meaning |
|---|---|
| `-a` | Keep the folder structure, permissions and dates |
| `-v` | List the files as they go |
| `-P` | Show progress, and keep partial files so it can resume |

**A slash at the end of the source changes the result:**

```bash
rsync -avP ~/Videos/Show  sid@10.156.70.71:~/Videos/    # creates ~/Videos/Show
rsync -avP ~/Videos/Show/ sid@10.156.70.71:~/Videos/    # dumps Show's contents into ~/Videos
```

You'll almost always want the version without the slash.

### Browsing: use sftp

When you don't remember where something is:

```bash
sftp sid@10.156.70.71
```

Then inside it:

| Command | What it does |
|---|---|
| `ls`, `cd`, `pwd` | Look around the other machine |
| `lls`, `lcd`, `lpwd` | Look around this machine |
| `get file.txt` | Download a file |
| `get -r folder` | Download a folder |
| `put file.txt` | Upload a file |
| `put -r folder` | Upload a folder |
| `bye` | Quit |

### Names with spaces

Wrap the whole remote part in quotes:

```bash
scp "sid@10.156.70.71:~/Downloads/My File.pdf" ~/Downloads/
scp "$HOME/Downloads/My File.pdf" "sid@10.156.70.71:~/Downloads/"
```

### Several files at once

```bash
# Send several named files
scp a.txt b.txt c.txt sid@10.156.70.71:~/Downloads/

# Send every PDF in this folder
scp ~/Downloads/*.pdf sid@10.156.70.71:~/Downloads/

# Get every PDF from the other machine (quotes are needed in zsh)
scp "sid@10.156.70.71:~/Downloads/*.pdf" ~/Downloads/
```

### Check the space first

Potato's disk is nearly full (4.7 GB free at the time of writing), while tomato
has hundreds of GB free. Compare before sending anything big to potato:

```bash
du -sh ~/Videos/Show                  # How big is it?
ssh sid@10.156.70.113 'df -h /'       # Room on potato?
```

---

## Finding the addresses

These addresses are handed out by the network, so they can change when a machine
reconnects, or when you move to another network. Run this on the machine you want
to reach:

```bash
ip -4 -br addr
```

Example output:

```
lo        UNKNOWN   127.0.0.1/8
wlp1s0    UP        10.156.70.71/24
```

Ignore `lo`. The address is the part before the `/`, so here it's `10.156.70.71`.
Wifi lines start with `wl`, wired ones with `en`.

Both machines also have to be on the same network.

---

## Troubleshooting

### `ssh potato` connects to the wrong place, or times out

`home/ssh.nix` defines the name `potato` as `192.168.1.24`, an address from a
different network. There's no `tomato` name at all. Use the full `sid@address`
form for now.

### `Connection timed out` or `No route to host`

The address has probably changed, or the machines are on different networks.
Find the address again on the other machine and check both are on the same wifi.

### `Permission denied (publickey)`

The other machine doesn't trust this machine's key. Compare them:

```bash
cat ~/.ssh/id_ed25519.pub            # On the machine you're connecting from
cat ~/.ssh/authorized_keys           # On the machine you're connecting to
```

The first line should appear in the second file. If it does, check permissions on
the machine you're connecting to:

```bash
chmod 700 ~/.ssh
chmod 600 ~/.ssh/authorized_keys
```

### `Connection refused`

The machine is reachable but the SSH server isn't answering. On that machine:

```bash
systemctl status sshd
```

### `WARNING: REMOTE HOST IDENTIFICATION HAS CHANGED!`

The address now belongs to a machine with a different identity. That's normal
after a reinstall, or if the other machine's address was reused. It could also
mean something is pretending to be your machine, so only continue if you can
explain it. If you can, forget the old entry and reconnect:

```bash
ssh-keygen -R 10.156.70.71
```

### `no matches found` in zsh

zsh tried to expand a `*` on your machine before SSH got it. Put the remote part
in quotes, as shown under [Several files at once](#several-files-at-once).

### See exactly what's going wrong

Add `-v` for a step-by-step log of the connection:

```bash
ssh -v sid@10.156.70.71 hostname
```

---

## Limits of this setup

- **Not part of your Nix config.** The keys live in each home folder. They survive
  rebuilds, but not a reinstall, and you'd need to repeat the steps above.
- **Tomato's key has no passphrase.** Anyone logged in as `sid` on tomato can reach
  potato without a password. Potato's key is also accepted by tomato, so treat
  access to either machine as access to both.
- **Local network only.** This works while both machines share a network. Tailscale
  is off on potato, so it isn't a way to connect them from elsewhere for now.
- **`prometheus` not included.** Neither machine has been set up to reach the old
  laptop.

### Removing access

To stop a machine logging in, delete its line from `~/.ssh/authorized_keys` on the
other machine. Lines end with a label: `sid@tomato` is tomato's key, and
`sid@nixos` is potato's key.

---

## Optional next step: short names

To type `ssh tomato` instead of the address, the names belong in `home/ssh.nix`.
Editing `~/.ssh/config` directly won't work, because Home Manager makes it
read-only. The entries would look like this:

```nix
"potato" = {
  HostName = "10.156.70.113";
  User = "sid";
  IdentityFile = "~/.ssh/id_ed25519";
};
"tomato" = {
  HostName = "10.156.70.71";
  User = "sid";
  IdentityFile = "~/.ssh/id_ed25519";
};
```

The catch is that these addresses can change, and you'd need to edit and rebuild
each time. So it's only worth doing once the machines have stable addresses, for
example if your router can reserve an address for each one.
