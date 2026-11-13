# Fonts font/default.nix can choose from. `name` is the family name programs
# ask fontconfig for (`fc-list : family` shows installed ones); `package`
# takes pkgs and returns the font's package, so modules/baseline.nix can
# install whichever font is active (fonts nixpkgs lacks live in ../pkgs).
{
  # Monospace (Nerd Font builds, so terminal/editor icons render).
  sauce-code-pro = {
    name = "SauceCodePro Nerd Font";
    package = pkgs: pkgs.nerd-fonts.sauce-code-pro;
  };
  jetbrains-mono = {
    name = "JetBrainsMono Nerd Font";
    package = pkgs: pkgs.nerd-fonts.jetbrains-mono;
  };
  geist-mono = {
    name = "GeistMono Nerd Font";
    package = pkgs: pkgs.nerd-fonts.geist-mono;
  };
  iosevka = {
    name = "Iosevka Nerd Font";
    package = pkgs: pkgs.nerd-fonts.iosevka;
  };

  # Google Sans Code: the monospace member of the Google Sans family. Not a
  # Nerd Font, but ghostty and kitty bundle the Nerd Font icons themselves
  # and Doom gets them from nerd-fonts.symbols-only.
  google-sans-code = {
    name = "Google Sans Code";
    package = pkgs: pkgs.googlesans-code;
  };

  # Sans-serif.
  google-sans-flex = {
    name = "Google Sans Flex";
    package = pkgs: pkgs.callPackage ../pkgs/google-sans-flex.nix { };
  };
  inter = {
    name = "Inter";
    package = pkgs: pkgs.inter;
  };
  noto-sans = {
    name = "Noto Sans";
    package = pkgs: pkgs.noto-fonts;
  };
  # Iosevka's quasi-proportional cut: same letterforms as the mono, so UI
  # text matches the terminal.
  iosevka-aile = {
    name = "Iosevka Aile";
    package = pkgs: pkgs.iosevka-bin.override { variant = "Aile"; };
  };

  # Serif.
  noto-serif = {
    name = "Noto Serif";
    package = pkgs: pkgs.noto-fonts;
  };
  alegreya = {
    name = "Alegreya";
    package = pkgs: pkgs.alegreya;
  };
  # Iosevka's slab-serif, quasi-proportional cut.
  iosevka-etoile = {
    name = "Iosevka Etoile";
    package = pkgs: pkgs.iosevka-bin.override { variant = "Etoile"; };
  };
}
