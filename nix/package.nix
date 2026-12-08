{
  lib,
  stdenvNoCC,
  makeWrapper,
  quickshell,
  matugen,
  perl,
  pipewire,
  libnotify,
  networkmanager,
  curl,
  iproute2,
  iputils,
  coreutils,
  gnugrep,
  gnused,
  procps,
  util-linux,
  findutils,
  ddcutil,
  wl-clipboard,
  ffmpeg-headless,
  xdg-utils,
  mpvpaper,
  qt6,
  # the commit and date this build comes from (the flake passes them); shown in Settings → About
  rev ? "unknown",
  date ? "",
}:

let
  # what the shell and its scripts call: qs itself, the apps' colors (matugen), screen
  # brightness (ddcutil), the clipboard (wl-copy: the launcher's answers), video wallpapers'
  # stills (ffmpeg) and their playing (mpvpaper), the browser for the Spotify sign-in (xdg-open), sounds (pw-play), the timer's
  # and reminders' notifications (notify-send), the network panel (nmcli, ip,
  # ping, curl), the small helpers (perl) and the usual tools
  runtimeDeps = [
    quickshell
    matugen
    perl
    pipewire
    libnotify
    networkmanager
    curl
    iproute2
    iputils
    coreutils
    gnugrep
    gnused
    procps
    util-linux
    findutils
    ddcutil
    wl-clipboard
    ffmpeg-headless
    xdg-utils
    mpvpaper
  ];
in
stdenvNoCC.mkDerivation {
  pname = "pulsar";
  version = lib.fileContents ../shell/VERSION;

  src = lib.cleanSource ../shell;

  nativeBuildInputs = [ makeWrapper ];
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/pulsar $out/bin
    cp -r . $out/share/pulsar
    chmod +x $out/share/pulsar/bin/pulsar $out/share/pulsar/assets/*.sh
    patchShebangs $out/share/pulsar
    echo "${rev} ${date}" > $out/share/pulsar/BUILD

    # the command line; the shell it starts inherits this PATH
    makeWrapper $out/share/pulsar/bin/pulsar $out/bin/pulsar \
      --prefix PATH : ${lib.makeBinPath runtimeDeps} \
      --prefix QML_IMPORT_PATH : ${qt6.qtmultimedia}/${qt6.qtbase.qtQmlPrefix} \
      --prefix QT_PLUGIN_PATH : ${qt6.qtmultimedia}/${qt6.qtbase.qtPluginPrefix}
    # (QtMultimedia, for video wallpapers: Quickshell's own build leaves it out; the
    # same Qt as quickshell's, so it loads into it)

    # the scripts Claude Code's hooks run, outside the shell: same tools
    for f in $out/share/pulsar/assets/*.sh; do
      wrapProgram "$f" --prefix PATH : ${lib.makeBinPath runtimeDeps}
    done

    runHook postInstall
  '';

  meta = {
    description = "A desktop shell for the niri Wayland compositor, built with Quickshell";
    homepage = "https://github.com/mathiasdavilaa/pulsar";
    platforms = lib.platforms.linux;
    mainProgram = "pulsar";
  };
}
