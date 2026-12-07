#!/bin/sh
# Colors the desktop's apps along with Pulsar's theme, through matugen and the
# templates in ../matugen (kitty, niri, GTK, Zed, Vesktop, fish; config.toml says
# where each file goes and how the app reloads).
#   system-colors.sh wallpaper <image>   Material You from the wallpaper
#   system-colors.sh tracing             the fixed Tracing palette (matugen/tracing.json)
# Nothing happens without matugen on PATH (the Nix package brings it).
shell="$(cd "$(dirname "$0")/.." && pwd)"
cfg="$shell/matugen/config.toml"
command -v matugen >/dev/null 2>&1 || exit 0
case "$1" in
wallpaper)
    [ -f "$2" ] || { echo "system-colors: no such image: $2" >&2; exit 1; }
    exec matugen image "$2" -c "$cfg" -m dark -q
    ;;
tracing)
    exec matugen json "$shell/matugen/tracing.json" -c "$cfg" -q
    ;;
*)
    echo "usage: system-colors.sh wallpaper <image> | tracing" >&2
    exit 2
    ;;
esac
