# zsh changes

What changed in the shell setup on 2026-10-30, and how to use it. All of it
lives in `home/zsh.nix` unless noted.

## Directory jumping: autojump → zoxide

- **autojump is removed**, from the oh-my-zsh plugin list in `home/zsh.nix`
  and from the `tools` set in `modules/packages.nix`.
- **zoxide is added** through `programs.zoxide`, with zsh integration on.

| Command | What it does |
|---|---|
| `z nixos` | Jump to `~/nixos`. Even `z ni` works once zoxide has learned it |
| `zi` | Pick a directory interactively with fzf |
| `z foo bar` | Best-ranked path that matches both words |
| `z -` | Back to the previous directory |
| `z ..` | Up one level, like `cd` |

zoxide starts with an empty history: `cd` into a directory once and `z` can
reach it after that.

## New oh-my-zsh plugins

`terraform` is kept. These are new:

| Plugin | What you get |
|---|---|
| `git` | Short aliases: `gst` status, `gco` checkout, `gcm` checkout main, `gp` push, `gl` pull, `gd` diff, `glog`, `gaa` add all, `gcmsg "msg"` commit |
| `sudo` | <kbd>Esc</kbd> <kbd>Esc</kbd> puts `sudo` in front of the current or last command |
| `extract` | `extract <file>` unpacks any archive format |
| `colored-man-pages` | Man pages in color |
| `copypath` | `copypath` copies the current directory's path to the clipboard |
| `copyfile` | `copyfile <f>` copies a file's contents to the clipboard |
| `copybuffer` | <kbd>Ctrl-O</kbd> copies the command line you're typing |
| `history` | `h` shows history, `hs <word>` searches it, `hsi` searches ignoring case |
| `systemd` | `sc-status`, `sc-restart`, and `scu-*` for user units |
| `gh` | Completions for the GitHub CLI |

Left out on purpose: `dirhistory`. Its <kbd>Alt</kbd>+arrow keys are taken by
niri's column focus, so they never reach zsh.

## SSH hosts moved to `home/ssh.nix`

The ssh host aliases (`op`, `gp`, `prometheus`) moved out of
`home/common.nix` into their own `home/ssh.nix`, with a new `potato` host
added. `flake.nix` imports it for every host, including potato's
`home/minimal.nix` set.

## Reverting

To go back to autojump: restore `"autojump"` in the oh-my-zsh plugin list,
add `autojump` back to `modules/packages.nix`, and delete the
`programs.zoxide` block.
