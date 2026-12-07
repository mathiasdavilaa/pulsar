#!/bin/sh
# Prints, as one JSON line, the agent state the hooks keep in files, so the shell can
# rebuild the agent pill and pending permission cards after a restart:
#   {"sessions": {"<id>": <since, s>}, "pending": [<request>, …], "tasks": {"<id>": <list>}}
# Sessions untouched for 6 h and requests older than their hook's 330 s budget are
# stale (their hook is gone) and get removed.
dir="${XDG_RUNTIME_DIR:-/tmp}/shell-agents"
exec perl -MJSON::PP -e '
    my $dir = $ARGV[0]; my $now = time;
    my %sessions; my @pending; my %tasks;
    for my $f (glob "$dir/sessions/*") {
        my $age = $now - (stat $f)[9];
        if ($age > 6 * 3600) { unlink $f; next }
        (my $id = $f) =~ s{.*/}{};
        open my $h, "<", $f or next; my $since = <$h> // $now; chomp $since;
        $sessions{$id} = $since + 0;
    }
    for my $f (glob "$dir/tasks/*.json") {
        if ($now - (stat $f)[9] > 12 * 3600) { unlink $f; next }
        (my $id = $f) =~ s{.*/}{}; $id =~ s{\.json$}{};
        open my $h, "<", $f or next; local $/; my $t = eval { JSON::PP->new->decode(<$h>) } or next;
        $tasks{$id} = $t;
    }
    for my $f (glob "$dir/*.req") {
        if ($now - (stat $f)[9] > 330) { unlink $f; next }
        open my $h, "<", $f or next; local $/; my $r = eval { JSON::PP->new->decode(<$h>) } or next;
        push @pending, $r;
    }
    print JSON::PP->new->canonical->encode({ sessions => \%sessions, pending => [ sort { $a->{id} cmp $b->{id} } @pending ], tasks => \%tasks }), "\n";
' "$dir"
