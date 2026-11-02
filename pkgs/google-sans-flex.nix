# Google Sans Flex, the variable sans of the Google Sans family. Not in
# nixpkgs (nor in its google-fonts snapshot), so it comes straight from the
# upstream release, which ships a single variable TTF.
{
  lib,
  stdenvNoCC,
  fetchzip,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "google-sans-flex";
  version = "5.000";

  src = fetchzip {
    url = "https://github.com/googlefonts/googlesans-flex/releases/download/v${finalAttrs.version}/GoogleSansFlex-v${finalAttrs.version}.zip";
    stripRoot = false;
    hash = "sha256-NkCK4oZtmkuVuMFnZiVMeJyG0zuy9Ew0sxUQXzA4oKY=";
  };

  installPhase = ''
    runHook preInstall
    install -Dm444 -t $out/share/fonts/truetype *.ttf
    runHook postInstall
  '';

  meta = {
    description = "Variable sans-serif from the Google Sans family";
    homepage = "https://github.com/googlefonts/googlesans-flex";
    license = lib.licenses.ofl;
    platforms = lib.platforms.all;
  };
})
