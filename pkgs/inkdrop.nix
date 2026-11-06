{
  lib,
  appimageTools,
  fetchurl,
}:
let
  pname = "inkdrop";
  version = "6.3.0";

  # Inkdrop ships no repo and isn't in nixpkgs, so the AppImage *is* the
  # upstream artifact.  The URL is not advertised anywhere: it comes from the
  # electron-builder publish config baked into the AppImage itself
  # (resources/app-update.yml -- provider s3, bucket inkdrop-dist, region
  # ap-northeast-1, path releases, acl public-read), which is what the
  # built-in updater fetches from.  Bump `version` and the hash together; the
  # bucket keeps old releases, so a pin stays fetchable.
  src = fetchurl {
    url = "https://inkdrop-dist.s3.ap-northeast-1.amazonaws.com/releases/inkdrop-${version}-x86_64-linux.AppImage";
    hash = "sha256-RTVso9LIRkozbor2LNV0c6gAzKjkUBha8Ef1YwYlqoo=";
  };

  # Unpacked separately from the wrapper so the .desktop and the icon tree can
  # be lifted out of it at build time.
  contents = appimageTools.extract { inherit pname version src; };
in
appimageTools.wrapType2 {
  inherit pname version src;

  # Electron's keyboard-layout mapping dlopen()s libxkbfile.so.1 at renderer
  # init.  It isn't in appimageTools' default FHS set (which carries
  # libxkbcommon and libxcb-xkb, but not this one), so the renderer dies on an
  # unhandled promise rejection -- `libxkbfile.so.1: cannot open shared object
  # file` -- and the window paints the theme background and nothing else.  The
  # app otherwise starts fine, so the failure looks like a hang rather than a
  # missing dependency.
  extraPkgs = pkgs: [ pkgs.libxkbfile ];

  # The AppImage carries two .desktop files.  app.inkdrop.Inkdrop.desktop is
  # the better one -- it already says `Exec=inkdrop %U` (so no AppRun rewrite)
  # and carries the MimeType, Categories and Keywords that the bare
  # inkdrop.desktop drops.  Its `Icon=app.inkdrop.Inkdrop` is the one problem:
  # that name only exists as a root-level png, outside any icon theme
  # directory, so nothing would resolve it.  The identical file *is* in the
  # hicolor tree as `inkdrop.png` (both 41881 bytes), so install the tree and
  # point Icon at that name instead.
  extraInstallCommands = ''
    install -Dm444 ${contents}/app.inkdrop.Inkdrop.desktop \
      $out/share/applications/inkdrop.desktop
    substituteInPlace $out/share/applications/inkdrop.desktop \
      --replace-fail 'Icon=app.inkdrop.Inkdrop' 'Icon=inkdrop'
    cp -r ${contents}/usr/share/icons $out/share/
  '';

  meta = {
    description = "Markdown note-taking app with an encrypted sync backend";
    homepage = "https://www.inkdrop.app/";
    license = lib.licenses.unfree; # paid, subscription; redistribution not granted
    platforms = [ "x86_64-linux" ];
    mainProgram = "inkdrop";
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
}
