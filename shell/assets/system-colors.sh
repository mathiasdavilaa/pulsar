#!/bin/sh
# Pulsar's colors, from one palette for the shell and the desktop's apps, through
# matugen and the templates in ../matugen (kitty, niri, GTK, Zed, Vesktop, fish;
# config.toml says where each file goes and how the app reloads).
#
#   system-colors.sh wallpaper <image> <scheme> <accent> <palette.json> <apps> [oled]
#       Material You from the wallpaper. scheme: a matugen scheme type without its
#       "scheme-" prefix (tonal-spot, vibrant, expressive). accent: "wallpaper"
#       puts the color taken from the image itself in the primary role (dark
#       mode keeps primary at a light pastel tone, which can look nothing like
#       the image), with text that contrasts; "material" keeps the pastel.
#       oled = 1 makes the background pure black (#000000, pixels off on OLED):
#       only the elements (accents, cards, buttons, borders) keep the colors.
#       The palette is written to <palette.json> (the shell reads it, so shell and
#       apps match); <apps> = 1 also renders the templates.
#   system-colors.sh tracing
#       The fixed Tracing palette (matugen/tracing.json) into the templates.
#
# Nothing happens without matugen on PATH (the Nix package brings it).
shell="$(cd "$(dirname "$0")/.." && pwd)"
cfg="$shell/matugen/config.toml"
command -v matugen >/dev/null 2>&1 || exit 0

case "$1" in
wallpaper)
    img=$2 scheme=${3:-vibrant} accent=${4:-wallpaper} out=$5 apps=${6:-1} oled=${7:-0}
    [ -f "$img" ] || { echo "system-colors: no such image: $img" >&2; exit 1; }
    [ -n "$out" ] || { echo "system-colors: no palette path" >&2; exit 2; }
    mkdir -p "$(dirname "$out")"
    matugen image "$img" -c "$cfg" -m dark -t "scheme-$scheme" --dry-run -j hex -q > "$out.tmp" || exit 1
    perl -MJSON::PP -0 -e '
        my ($in, $accent, $oled) = @ARGV;
        open my $f, "<", $in or die; local $/; my $d = JSON::PP->new->decode(<$f>);
        my $c = $d->{colors};
        my $get = sub { $c->{$_[0]}{default}{color} };
        my $set = sub { my ($k, $v) = @_; $c->{$k}{$_}{color} = $v for qw(dark default light) };
        # WCAG relative luminance and contrast
        my $lum = sub {
            my @v = map { my $x = hex($_) / 255; $x <= 0.03928 ? $x / 12.92 : (($x + 0.055) / 1.055) ** 2.4 }
                ($_[0] =~ /^#(..)(..)(..)/);
            0.2126 * $v[0] + 0.7152 * $v[1] + 0.0722 * $v[2];
        };
        my $contrast = sub { my ($a, $b) = map { $lum->($_) } @_; ($a > $b ? $a + 0.05 : $b + 0.05) / ($a > $b ? $b + 0.05 : $a + 0.05) };
        if ($accent eq "wallpaper") {
            my $src = $get->("source_color");
            # only when it stands out on the background; a very dark source keeps the pastel
            if ($src && $contrast->($src, $get->("surface")) >= 2.5) {
                my $fg = $contrast->($src, $get->("on_surface")) >= $contrast->($src, $get->("surface"))
                    ? $get->("on_surface") : $get->("surface");
                $set->("primary", $src);
                $set->("on_primary", $fg);
                $set->("surface_tint", $src);
            }
        }
        # OLED: the ground is pure black; the containers above it keep their tint,
        # so the elements still carry the colors
        if ($oled) {
            $set->($_, "#000000") for qw(background surface surface_dim surface_container_lowest);
            $d->{base16}{base00}{$_}{color} = "#000000" for qw(dark default light);
        }
        print JSON::PP->new->canonical->encode($d);
    ' "$out.tmp" "$accent" "$oled" > "$out" || exit 1
    rm -f "$out.tmp"
    [ "$apps" = 1 ] && exec matugen json "$out" -c "$cfg" -q
    exit 0
    ;;
tracing)
    exec matugen json "$shell/matugen/tracing.json" -c "$cfg" -q
    ;;
*)
    echo "usage: system-colors.sh wallpaper <image> <scheme> <accent> <palette.json> <apps> [oled] | tracing" >&2
    exit 2
    ;;
esac
