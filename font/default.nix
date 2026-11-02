# The one switch for desktop fonts, the font counterpart of theme/default.nix.
# Every program that names a font (fontconfig defaults, GTK/Qt via stylix,
# ghostty, kitty, zathura, greyline, doom emacs) reads from what this file
# returns, so changing a name below and rebuilding changes all of them.
#
# Pick each slot from the names in ./catalog.nix (add a font there first if
# it is not listed):
#   mono   terminals, editors, code, the PDF reader
#   sans   UI text: GTK/Qt apps, bars, the greyline clock
#   serif  documents and web pages that ask for serif
#
# Noctalia keeps its own font choice in its runtime settings, so after a
# rebuild that changes a font, also set it in noctalia settings → General.
let
  catalog = import ./catalog.nix;
in
{
  mono = catalog.sauce-code-pro;
  sans = catalog.google-sans-flex;
  serif = catalog.noto-serif;
}
