{
  lib,
  stdenvNoCC,
  makeWrapper,
  quickshell,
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
}:

let
  # what the shell and its scripts call: qs itself, sounds (pw-play), the timer's
  # and reminders' notifications (notify-send), the network panel (nmcli, ip,
  # ping, curl), the small helpers (perl) and the usual tools
  runtimeDeps = [
    quickshell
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
  ];
in
stdenvNoCC.mkDerivation {
  pname = "pulsar";
  version = "0.1.0";

  src = lib.cleanSource ../shell;

  nativeBuildInputs = [ makeWrapper ];
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/pulsar $out/bin
    cp -r . $out/share/pulsar
    chmod +x $out/share/pulsar/bin/pulsar $out/share/pulsar/assets/*.sh
    patchShebangs $out/share/pulsar

    # the command line; the shell it starts inherits this PATH
    makeWrapper $out/share/pulsar/bin/pulsar $out/bin/pulsar \
      --prefix PATH : ${lib.makeBinPath runtimeDeps}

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
