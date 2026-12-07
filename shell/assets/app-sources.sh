#!/bin/sh
# Where each app comes from, for the launcher's source badge. Prints
#   {"distro": "<os-release ID>", "apps": {"<desktop id>": "<source>", …}}
# with source one of: nix, flatpak, snap, steam, appimage, local, or the distro's
# package manager by its os-release ID (arch, debian, ubuntu, fedora, opensuse…).
# It looks at each .desktop file's real path (a Nix store path, a Flatpak export,
# /usr/share…) and its Exec line (Steam game shortcuts, AppImages). Desktop ids
# follow the spec: the path under applications/, "/" → "-", without ".desktop";
# the first directory in XDG_DATA_DIRS order wins, like the entries themselves.
exec perl -MJSON::PP -MCwd=realpath -e '
    my $home = $ENV{HOME};
    my @dirs = ($ENV{XDG_DATA_HOME} || "$home/.local/share",
        split(/:/, $ENV{XDG_DATA_DIRS} || "/usr/local/share:/usr/share"));
    my $distro = "";
    if (open my $o, "<", "/etc/os-release") {
        while (<$o>) { $distro = lc $1 if /^ID="?([^"\n]+)/ }
    }
    my %out;
    sub walk {
        my ($base, $dir) = @_;
        opendir my $d, $dir or return;
        for my $n (sort readdir $d) {
            next if $n =~ /^\./;
            my $p = "$dir/$n";
            if (-d $p) { walk($base, $p); next }
            next unless $n =~ /\.desktop$/;
            (my $id = substr($p, length($base) + 1)) =~ s{/}{-}g;
            $id =~ s/\.desktop$//;
            next if exists $out{$id};
            my $real = realpath($p) // $p;
            my $exec = "";
            if (open my $f, "<", $p) {
                while (<$f>) { if (/^Exec=(.*)/) { $exec = $1; last } }
            }
            my $s = $exec =~ m{steam://rungameid} ? "steam"
                : $exec =~ /\.appimage\b/i || $real =~ /\.appimage/i ? "appimage"
                : $real =~ m{/flatpak/} || $exec =~ /\bflatpak run\b/ ? "flatpak"
                : $real =~ m{^/nix/store/} ? "nix"
                : $real =~ m{^/(var/lib/snapd|snap)/} || $exec =~ m{^/snap/} ? "snap"
                : $real =~ m{^\Q$home\E/} ? "local"
                : $real =~ m{^/usr/} ? ($distro || "system")
                : "local";
            $out{$id} = $s;
        }
    }
    for my $dir (@dirs) {
        next unless $dir;
        walk("$dir/applications", "$dir/applications") if -d "$dir/applications";
    }
    print JSON::PP->new->canonical->encode({ distro => $distro, apps => \%out });
'
