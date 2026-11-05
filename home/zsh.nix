{
  pkgs,
  lib,
  hostName,
  ...
}:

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
      tm = "tmux";
      nv = "nvim";
      whereami = "echo ${hostName}";
      battery-health = "upower -i /org/freedesktop/UPower/devices/battery_BAT0";
      lh = "lazyssh";
      ya = "yazi";
      # Android USB: mount MTP → yazi; bulk pull via ADB
      pm = "phone-mount";
      pu = "phone-umount";
      pp = "phone-pull";
      cdn = "cd ~/nixos";
      hr = "herdr";
      psphone = "phone-status";
      lg = "lazygit";
      nf = "nvim $(fzf --preview 'cat {}')";
      borg_backup = "systemctl restart borgbackup-job-${hostName}-home";
      borg_logs = "journalctl -u borgbackup-job-${hostName}-home";
      port_forward = "while true ; do date ; natpmpc -a 1 0 udp 60 -g 10.2.0.1 && natpmpc -a 1 0 tcp 60 -g 10.2.0.1 || { echo -e 'ERROR with natpmpc command \a' ; break ; } ; sleep 45 ; done";

      # rebuild the machine you're currently on
      nre = "nh os switch .#${hostName}";
      re = "sudo nixos-rebuild switch --flake .#${hostName}";

      # Only one host left, so `nre`/`re` above already cover it. Named
      # per-host aliases come back if a second machine does.
      re-prometheus = "sudo nixos-rebuild switch --flake .#prometheus";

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
      ytv = "yt-dlp -P $HOME/Videos/Clips -o '%(uploader)s/%(title)s.%(ext)s'";

      ha = "hledger add";
      py = "python3";
      rm = "trash";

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
      # Auto-tmux per niri workspace — disabled in favour of herdr.
      # (lib.mkOrder 100 ''
      #   if [ -z "$TMUX" ]; then
      #     ws=$(niri msg focused-window 2>/dev/null | grep "Workspace ID:" | awk '{print $NF}')
      #     [ -z "$ws" ] && ws="tty"
      #     exec tmux new-session -A -s "ws-$ws"
      #   fi                '')

      (lib.mkOrder 500 ''
        # fzf keybindings: Ctrl-T (files), Ctrl-R (history), Alt-C (cd)
        source "${pkgs.fzf}/share/fzf/key-bindings.zsh"

        # niri grabs Alt+C compositor-side for the universal copy binding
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
      (lib.mkOrder 1500 ''
        eval "$(${lib.getExe pkgs.starship} init zsh)"
      '')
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
}
