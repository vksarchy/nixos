builtins.length
  [
    "vim"
    "git"
    "htop"
  ]

  {
    nix.settings.experimental-features = [
      "nix-command"
      "flakes"
    ];
  }
