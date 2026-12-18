{
  config,
  pkgs,
  lib,
  hostName,
  ...
}:
let
  # The offline Rust documentation set, installed by modules/packages.nix.
  # "docs" rather than "rust" in the path is nixpkgs' own layout for this
  # output, not a typo.
  rustDocs = "${pkgs.rustPackages.rustc-unwrapped.doc}/share/doc/docs/html";

  chattr = lib.getExe' pkgs.e2fsprogs "chattr";
  histFile = config.programs.zsh.history.path;
in
{
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true; # This handles the fast caching for Nix
  };

  # Replaces autojump: `z <part>` jumps to the best-ranked match, `zi` picks with fzf.
  programs.zoxide = {
    enable = true;
    enableZshIntegration = true;
  };

  programs.zsh = {
    enable = true;
    enableCompletion = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;
    autocd = true;
    shellAliases = {
      ls = "eza";
      nv = "nvim";
      mu = "termusic";
      whereami = "echo ${hostName}";
      battery-health = "upower -i /org/freedesktop/UPower/devices/battery_BAT0";
      # Android USB: bulk pull via ADB
      pp = "phone-pull";
      cdn = "cd ~/nixos";
      cdr = "cd ~/rust";
      # herdr is launched by hand, on purpose: there is no auto-attach in
      # initContent any more.  Plain `hr` uses herdr's single default
      # session, so two terminals running it mirror the same view -- for a
      # session of its own per workspace, `herdr --session <name>`.
      hr = "herdr";
      psphone = "phone-status";
      lg = "lazygit";
      lh = "lazyssh";
      ya = "yazi";
      nf = "nvim $(fzf --preview 'cat {}')";

      ns = "nix-search-tv print | fzf --preview 'nix-search-tv preview {}' --scheme history";

      # Offline Rust docs.  Worth preferring over the website while learning:
      # these match the installed rustc exactly, they work on a train, and
      # `ruststd` is the page you should end up on several times an hour.
      rustbook = "xdg-open ${rustDocs}/book/index.html";
      ruststd = "xdg-open ${rustDocs}/std/index.html";
      rustex = "xdg-open ${rustDocs}/rust-by-example/index.html";
      rustdocs = "xdg-open ${rustDocs}/index.html";
      port_forward = "while true ; do date ; natpmpc -a 1 0 udp 60 -g 10.2.0.1 && natpmpc -a 1 0 tcp 60 -g 10.2.0.1 || { echo -e 'ERROR with natpmpc command \a' ; break ; } ; sleep 45 ; done";

      # rebuild the machine you're currently on
      nre = "nh os switch .#${hostName}";
      # re = "sudo nixos-rebuild switch --flake .#${hostName}";

      # -S abr overrides the HLS protocol preference in config/yt-dlp/config,
      # which would otherwise pick the lower-quality HLS AAC track for rips.
      ytm = "yt-dlp -x -S abr";
      yt = "yt-dlp";

      # Straight into the Jellyfin Clips library (type Home Videos), one
      # folder per channel. -P rather than cd-ing there first, because
      # yt-dlp otherwise writes to the current directory: a file landing at
      # the ~/Videos root is both unserved until the next videos-tidy and at
      # risk of being misread as a TV episode, since a title like "Why
      # Severance S02E05 Broke Everyone" matches the SxxExx pattern.
      # -f rather than another -S: the host codec preference in common.nix
      # (vcodec:vp9) sorts codec ahead of resolution, so a video whose only
      # VP9 rendition is 360p -- YouTube publishes VP9 unevenly -- lands at
      # 360p with 1080p60 H.264 sitting right there. Excluding AV1 by filter
      # instead lets res lead while still never selecting the one codec this
      # GPU cannot decode, with H.264 as the fallback where VP9 is missing at
      # the top resolution. proto:m3u8 is repeated because a later -S is
      # prepended to earlier ones: without it, res would outrank the shared
      # HLS preference and reopen the 403 cutoff on direct https.
      # -P temp: keeps the .part/-FragN files on the local disk instead of the
      # symlinked ~/Videos (-> /mnt/karuppu); the final file is moved over once
      # merged. Fragment churn on the symlinked path hit "No such file" races.
      ytv = "yt-dlp -P $HOME/Videos/Clips -P temp:$HOME/.cache/ytv -o '%(uploader)s/%(title)s.%(ext)s' -f 'bv*[vcodec!~=av01][height<=1440]+ba/b' -S proto:m3u8,res,fps";

      ha = "hledger add";
      py = "python3";

      # PDF → Markdown (loads Documents/Dev-Projects/pdftomd env via direnv; works from any cwd)
      pdfmd = "direnv exec $HOME/Documents/Dev-Projects/pdftomd pdfmd";

      serv = "systemctl --type=service";
      running = "systemctl --type=service --state=running";
      failed = "systemctl --failed";

      # Corne v4: USB freeze diagnostics (error -71 / disconnects)
      corne-watch = "journalctl -kf --no-hostname | rg -i --line-buffered 'usb 1-1|foostan|Corne|error -71|device descriptor|device not accept'";
      corne-log = "journalctl -b --no-pager --no-hostname | rg -i 'usb 1-1:.*(disconnect|reset|error|not respond)|foostan Corne'";

    };
    initContent = lib.mkMerge [
      (lib.mkOrder 500 ''
        # fzf keybindings: Ctrl-T (files), Ctrl-R (history), Alt-C (cd)
        source "${pkgs.fzf}/share/fzf/key-bindings.zsh"

        # niri/qtile grab Alt+C WM-side for the universal copy binding
        # (modules/clipboard.nix), so the key never reaches zsh.  Move fzf's cd
        # widget to Alt-Shift-C, which still arrives here as ESC C.
        bindkey -r '^[c'
        bindkey '^[C' fzf-cd-widget

        # Ctrl-T: file/dir search with compact preview (right pane, 35% width)

        export FZF_CTRL_T_OPTS="--preview 'cat -n {} 2>/dev/null | head -500 || eza --tree --level=2 --color=always {} 2>/dev/null' --preview-window 'right,35%,wrap,border-left'"

        # Ctrl-R: history with preview (for multi-line commands)
        export FZF_CTRL_R_OPTS="--preview 'echo {}' --preview-window 'down,3,hidden'"
      '')
      (lib.mkOrder 900 ''
        # Anthropic API key: decrypted by agenix at boot, never in this repo
        if [ -r /run/agenix/anthropic-key ]; then
          export ANTHROPIC_API_KEY="$(< /run/agenix/anthropic-key)"
        fi
        # DeepSeek key for howcopy: point at the agenix-decrypted file rather
        # than exporting the raw value, so it never sits in `env` output.
        if [ -r /run/agenix/deepseek-key ]; then
          export HOWCOPY_DEEPSEEK_API_KEY_FILE=/run/agenix/deepseek-key
        fi
      '')
      (lib.mkOrder 1000 ''
        export EZA_CONFIG_DIR="$HOME/.config/eza"
        export EZA_ICONS_AUTO=1

        # Corne v4 USB power / presence check
        corne-status() {
          echo "=== lsusb ==="
          lsusb | rg -i 'corne|4653' || echo "(not present)"
          echo "=== power ==="
          local found=0
          for d in /sys/bus/usb/devices/*; do
            [ -f "$d/idVendor" ] || continue
            [ "$(cat "$d/idVendor" 2>/dev/null)" = "4653" ] || continue
            found=1
            printf '%s product=%s control=%s autosuspend=%s runtime=%s\n' \
              "$d" \
              "$(cat "$d/product" 2>/dev/null)" \
              "$(cat "$d/power/control" 2>/dev/null)" \
              "$(cat "$d/power/autosuspend" 2>/dev/null)" \
              "$(cat "$d/power/runtime_status" 2>/dev/null)"
          done
          [ "$found" -eq 1 ] || echo "(no sysfs node for 4653)"
          echo "=== kanata ==="
          systemctl is-active kanata-main 2>/dev/null || true
        }

        # `doom sync` regenerates ~/.config/emacs/.local/etc/@/init.<ver>.el,
        # but a daemon that is already up keeps serving the pre-sync state --
        # which looks like "my config changes did nothing".  The activation
        # script in modules/emacs/hm.nix only restarts on a stamp move (Emacs
        # version or pinned Doom rev), so a hand-run sync needs this.
        # try-restart, not restart: with no daemon up there is nothing to
        # refresh, and emacs.service is PartOf=graphical-session.target.
        doomsync() {
          "$HOME/.config/emacs/bin/doom" sync "$@" || return
          systemctl --user try-restart emacs.service
        }
      '')
      # 1100, not 1000: home-manager emits its own history block (HISTFILE,
      # HISTSIZE, the setopt loop) between orders 900 and 1000, and this needs
      # $HISTFILE to already be set.  Still well before the first prompt, which
      # is where zsh actually reads the file.
      (lib.mkOrder 1100 ''
        # This machine has no usable battery and runs straight off mains, so it
        # dies hard whenever the power does.  zsh never fsyncs $HISTFILE, and
        # ext4's delayed allocation can commit the inode's new size while the
        # data blocks behind it are still unwritten -- so the file comes back
        # with a run of NUL bytes where the last appends should have been.  zsh
        # rejects the *whole* file for that ("corrupt history file"), and
        # because SHARE_HISTORY re-reads it before every prompt, the message
        # comes back on every line, in every terminal.
        #
        # APPEND_HISTORY (see history.append below) stopped the old failure
        # where an exiting shell rewrote the file from scratch, but it cannot
        # help here: appends land *past* the hole instead of overwriting it, so
        # the damage is permanent until something removes it.  Hit on
        # 2026-11-04, 2026-11-06 and 2026-11-08.
        #
        # This block is now only the fallback: home.activation.syncZshHistory
        # below stops the hole from forming in the first place.  Keep both --
        # the attribute is per-inode and per-filesystem, so anything that
        # replaces the file or moves it off ext4 silently drops it, and a
        # history file that is already damaged still has to be repaired once.
        #
        # NUL is never valid inside a history entry, so deleting the run is
        # lossless for every line that did survive, and it rejoins the lines on
        # either side of the hole.  The entries the hole ate are gone either
        # way.  Rewrite-and-rename rather than truncate-in-place so a second
        # power cut mid-repair leaves the original intact; that drops the inode
        # out from under any shell already holding it, which is fine because
        # the only shell that ever finds a hole is the first one after the boot
        # that follows the crash.
        () {
          [[ -o interactive && -w $HISTFILE ]] || return 0
          local -i size=$(wc -c < $HISTFILE) kept=$(tr -d '\000' < $HISTFILE | wc -c)
          (( size > kept )) || return 0

          # Create and mark the replacement before filling it.  S_SYNC (see
          # home.activation.syncZshHistory below) is a property of the inode,
          # not of the path, so the mv drops it -- and a repaired history file
          # that has silently lost its protection is exactly the file the next
          # power cut puts a fresh hole in.  command rm, because `rm` is
          # aliased to trash and that alias happens to be defined after this
          # block today only by accident of ordering.
          local tmp=$HISTFILE.scrub.$$
          : > $tmp && chmod 600 $tmp && ${chattr} +S $tmp 2>/dev/null
          if tr -d '\000' < $HISTFILE > $tmp; then
            mv -f $tmp $HISTFILE
            print -ru2 -- "zsh: dropped $(( size - kept )) NUL bytes from $HISTFILE (unclean shutdown)"
          else
            command rm -f $tmp
          fi
        }
      '')
      # No starship init here: programs.starship.enableZshIntegration in
      # home/common.nix already emits one, and the HM import set in flake.nix
      # pairs it with this file.  A second
      # eval only re-registered the precmd hooks, and it was the unguarded one
      # -- home-manager wraps its init in `[[ $TERM != "dumb" ]]`, which is
      # what keeps the prompt escapes out of dumb terminals like TRAMP's.
    ];
    history = {
      size = 10000;

      # APPEND_HISTORY.  Off by default in home-manager, which means every
      # exiting shell truncates ~/.zsh_history and rewrites it whole.  A power
      # cut inside that window leaves ext4 with the extended file size but
      # unwritten blocks -- a NUL-padded tail that zsh rejects with "corrupt
      # history file" (hit on 2026-11-04, after a `shutdown now`).  Appending
      # removes the rewrite entirely.  SHARE_HISTORY and HIST_FCNTL_LOCK are
      # already on and handle the incremental writes and cross-session locking.
      append = true;
    };
    oh-my-zsh = {
      enable = true;
      package = pkgs.oh-my-zsh;
      plugins = [
        "git"
        "sudo" # Esc Esc prefixes sudo
        "extract"
        "colored-man-pages"
        "copypath"
        "copyfile"
        "copybuffer" # Ctrl-O copies the command line
        "history"
        "systemd"
        "gh"
        "terraform"
      ];
    };
  };

  # ── Why ~/.zsh_history stopped growing NUL holes ──────────────────────────
  # The scrub in initContent above repairs the damage after a crash, and loses
  # whatever the hole ate.  This is the other half: ext4's S_SYNC attribute
  # ("chattr +S") makes every write to this one file synchronous, so a
  # completed append is on disk before write() returns and a power cut can no
  # longer leave an allocated-but-unwritten range behind it.
  #
  # Per-file rather than mounting /home with `sync`: history is a few dozen
  # bytes per command, so this buys one flush per prompt on one inode instead
  # of a synchronous filesystem.  ext2/3/4 only -- chattr fails on tmpfs, zfs
  # and btrfs, which is why the failure is a warning and not an error; the
  # scrub above is what keeps those hosts working.
  home.activation.syncZshHistory = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    # touch, not just a test: on a fresh machine zsh has not written it yet,
    # and the attribute has to be on the inode before the first append.
    # chattr +S is idempotent, so there is nothing to check for first.
    touch ${histFile}
    chmod 600 ${histFile}
    ${chattr} +S ${histFile} 2>/dev/null || echo \
      "warning: could not set +S on ${histFile}; history survives a crash" \
      "only via the NUL scrub in .zshrc" >&2
  '';
}
