# mov-cli with the jellyplex (Jellyfin/Plex) and youtube plugins. The nixpkgs
# package ships only mov-cli-test, and mov-cli finds plugins by importing them
# from its own Python environment, so they have to be propagated inputs here
# rather than separate packages on PATH.
#
# The plugins are installed from the PyPI wheels. Neither declares mov-cli as
# a dependency (that would be a cycle), so they can't be import-checked on
# their own: they import mov_cli at load time.
{
  chafa,
  mov-cli,
  python3Packages,
}:
let
  plugin =
    {
      pname,
      version,
      hash,
      dependencies,
      postInstall ? "",
    }:
    python3Packages.buildPythonPackage {
      inherit
        pname
        version
        dependencies
        postInstall
        ;
      format = "wheel";
      src = python3Packages.fetchPypi {
        inherit version hash;
        pname = builtins.replaceStrings [ "-" ] [ "_" ] pname;
        format = "wheel";
        dist = "py3";
        python = "py3";
      };
    };

  jellyplex = plugin {
    pname = "mov-cli-jellyplex";
    version = "1.1.3";
    hash = "sha256-tg7Nfd6KE8C7jcHLF1QTZj09F9k8iUcWQhZ/+6uqmBo=";
    dependencies = with python3Packages; [
      requests
      plexapi
    ];
  };

  youtube = plugin {
    pname = "mov-cli-youtube";
    version = "1.3.11";
    hash = "sha256-Z0Y7gtnC0EIoOPWhZQbeQohGHDurPWLD+9Vo7V8K5OU=";
    dependencies = with python3Packages; [
      requests
      pytubefix
      yt-dlp
    ];
    # The scraper asks yt-dlp for "best", a single stream with both video and
    # audio. YouTube no longer serves those for most videos, so extraction
    # fails with "Requested format is not available". The plugin picks its
    # own separate video and audio streams from the full format list
    # afterwards, so the selector only has to not fail.
    postInstall = ''
      substituteInPlace $out/${python3Packages.python.sitePackages}/mov_cli_youtube/yt_dlp.py \
        --replace-fail '"format": "best"' '"format": "bestvideo+bestaudio/best"'
    '';
  };
in
mov-cli.overridePythonAttrs (old: {
  # chafa draws the thumbnails in the fzf menu (`preview = true` in the config).
  # One list element per argv word: makeWrapperArgs is passed to wrapProgram as
  # a quoted bash array, so "--prefix PATH : <path>" as a single string arrives
  # as one argument and makeWrapper dies on it.
  makeWrapperArgs = old.makeWrapperArgs ++ [
    "--prefix"
    "PATH"
    ":"
    "${chafa}/bin"
  ];
  propagatedBuildInputs = old.propagatedBuildInputs ++ [
    jellyplex
    youtube
  ];
})
