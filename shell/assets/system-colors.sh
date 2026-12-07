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
        my ($in, $accent, $oled, $scheme) = @ARGV;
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
        # CIELAB (D65) both ways; L is close to Material tone, so the accent family
        # below can sit at the dark scheme tones
        my $lin = sub { my $x = $_[0]; $x <= 0.04045 ? $x / 12.92 : (($x + 0.055) / 1.055) ** 2.4 };
        my $gam = sub { my $x = $_[0]; $x <= 0.0031308 ? 12.92 * $x : 1.055 * $x ** (1 / 2.4) - 0.055 };
        my $tolab = sub {
            my ($r, $g, $b) = map { $lin->(hex($_) / 255) } ($_[0] =~ /^#(..)(..)(..)/);
            my @xyz = (0.4124 * $r + 0.3576 * $g + 0.1805 * $b,
                       0.2126 * $r + 0.7152 * $g + 0.0722 * $b,
                       0.0193 * $r + 0.1192 * $g + 0.9505 * $b);
            my @w = (0.95047, 1, 1.08883);
            my @f = map { my $t = $xyz[$_] / $w[$_]; $t > 216 / 24389 ? $t ** (1 / 3) : (24389 / 27 * $t + 16) / 116 } 0 .. 2;
            (116 * $f[1] - 16, 500 * ($f[0] - $f[1]), 200 * ($f[1] - $f[2]));
        };
        # lightness, chroma, hue (radians) to hex, lowering the chroma until it fits sRGB
        my $fromlch = sub {
            my ($L, $C, $h) = @_;
            my $inv = sub { my $t = $_[0]; $t ** 3 > 216 / 24389 ? $t ** 3 : (116 * $t - 16) / (24389 / 27) };
            for (my $k = $C; $k >= 0; $k -= 0.5) {
                my $fy = ($L + 16) / 116;
                my $fx = $fy + $k * cos($h) / 500;
                my $fz = $fy - $k * sin($h) / 200;
                my @xyz = ($inv->($fx) * 0.95047, ($L > 8 ? $fy ** 3 : $L / (24389 / 27)), $inv->($fz) * 1.08883);
                my @rgb = ( 3.2406 * $xyz[0] - 1.5372 * $xyz[1] - 0.4986 * $xyz[2],
                           -0.9689 * $xyz[0] + 1.8758 * $xyz[1] + 0.0415 * $xyz[2],
                            0.0557 * $xyz[0] - 0.2040 * $xyz[1] + 1.0570 * $xyz[2]);
                next if grep { $_ < -0.001 || $_ > 1.001 } @rgb;
                return sprintf "#%02x%02x%02x",
                    map { my $v = $gam->($_ < 0 ? 0 : $_ > 1 ? 1 : $_); int($v * 255 + 0.5) } @rgb;
            }
            return "#000000";
        };
        # how the intensity treats the image own color: Soft takes it calmer, Vivid
        # stronger; Playful keeps the scheme own primary (expressive turns the hue on
        # purpose, which the image color would undo)
        my %strength = ("tonal-spot" => 0.65, "vibrant" => 1.3);
        if ($accent eq "wallpaper" && exists $strength{$scheme}) {
            my $src = $get->("source_color");
            my ($L, $A, $B) = $src ? $tolab->($src) : (0, 0, 0);
            my $chroma = sqrt($A * $A + $B * $B);
            my $h = atan2($B, $A);
            my $acc = $fromlch->($L, $chroma * $strength{$scheme}, $h);
            # Only a color the image really has: a greyish source would make the accent
            # grey and the three intensities look alike, so those keep the scheme own
            # primary. And only one that stands out on the ground.
            if ($src && $chroma >= 18 && $contrast->($acc, $get->("surface")) >= 2.5) {
                $chroma = sqrt(($tolab->($acc))[1] ** 2 + ($tolab->($acc))[2] ** 2);
                my $fg = $contrast->($acc, $get->("on_surface")) >= $contrast->($acc, $get->("surface"))
                    ? $get->("on_surface") : $get->("surface");
                $set->("primary", $acc);
                $set->("on_primary", $fg);
                $set->("surface_tint", $acc);
                # the rest of the primary family in the same hue, at the dark scheme tones,
                # so containers and fixed colors match the accent
                my $cap = sub { $chroma < $_[0] ? $chroma : $_[0] };
                $set->("primary_container", $fromlch->(30, $cap->(48), $h));
                $set->("on_primary_container", $fromlch->(90, $cap->(24), $h));
                $set->("inverse_primary", $fromlch->(40, $cap->(56), $h));
                $set->("primary_fixed", $fromlch->(90, $cap->(24), $h));
                $set->("primary_fixed_dim", $fromlch->(80, $cap->(40), $h));
                $set->("on_primary_fixed", $fromlch->(10, $cap->(24), $h));
                $set->("on_primary_fixed_variant", $fromlch->(30, $cap->(48), $h));
            }
        }
        # OLED: the ground is pure black; the containers above it keep their tint,
        # so the elements still carry the colors
        if ($oled) {
            $set->($_, "#000000") for qw(background surface surface_dim surface_container_lowest);
            $d->{base16}{base00}{$_}{color} = "#000000" for qw(dark default light);
        }
        print JSON::PP->new->canonical->encode($d);
    ' "$out.tmp" "$accent" "$oled" "$scheme" > "$out" || exit 1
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
