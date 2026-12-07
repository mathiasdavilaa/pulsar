#!/bin/sh
# Claude Code status line command, installed by claude-connect.sh only when no
# status line was set. Claude Code pipes it the session JSON, whose `rate_limits`
# carries the plan windows (five_hour, seven_day…: used_percentage, resets_at) —
# the same numbers /usage shows, with no API call and no login involved. This
# saves them for the shell's agents panel and prints nothing (the terminal's
# status line stays empty).
out="${XDG_STATE_HOME:-$HOME/.local/state}/shell-agents/claude-limits.json"
mkdir -p "$(dirname "$out")"
perl -MJSON::PP -e '
    local $/; my $d = eval { JSON::PP->new->decode(<STDIN>) } or exit 0;
    my $rl = $d->{rate_limits} or exit 0;
    open(my $fh, ">", "$ARGV[0].tmp") or exit 0;
    print $fh JSON::PP->new->canonical->encode({ rate_limits => $rl, updated => time() });
    close $fh;
    rename "$ARGV[0].tmp", $ARGV[0];
' "$out"
exit 0
