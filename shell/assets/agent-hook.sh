#!/bin/sh
# Claude Code hook for UserPromptSubmit / Stop / StopFailure / SessionEnd (and
# PostToolUse on the task tools: the task list for the progress view): tells the
# shell's island whether the agent is working (the "Working" pill) and, when it
# stops, the first line of its last message (the pill shows it for a moment).
# Observe-only: prints nothing and always exits 0, so it never changes what Claude
# Code does.
shell="$(cd "$(dirname "$0")/.." && pwd)"
input=$(cat)
field() {
    printf '%s' "$input" | perl -MJSON::PP -CS -e '
        local $/; my $d = eval { JSON::PP->new->decode(<STDIN>) } or exit 0;
        my $k = $ARGV[0];
        if ($k eq "session") { my $s = $d->{session_id} // ""; $s =~ s/[^A-Za-z0-9_-]//g; print $s || "x"; exit 0 }
        if ($k eq "event") { print $d->{hook_event_name} // ""; exit 0 }
        # the first meaningful line of the last message (headings skipped while there is
        # prose), markdown stripped, short
        my $m = $d->{last_assistant_message} // ""; $m = $m->{text} // "" if ref $m eq "HASH";
        my @lines = split /\n/, $m;
        my @prose = grep { /\S/ && !/^\s*#/ } @lines;
        for my $l (@prose ? @prose : @lines) {
            $l =~ s/^\s*(?:[#>*+-]+|\d+\.)\s*//; $l =~ s/[`*_]+//g; $l =~ s/\s+/ /g; $l =~ s/^\s+|\s+$//g;
            next unless length $l;
            print length($l) > 140 ? substr($l, 0, 140) . "…" : $l; last;
        }
    ' "$1"
}
event=$(field event)
[ -n "$event" ] || exit 0
session=$(field session)
run="${XDG_RUNTIME_DIR:-/tmp}/shell-agents"

# the task list, for the agent pill's progress view: TodoWrite replaces it whole,
# TaskCreate / TaskUpdate edit it item by item. Kept per session in a file (it
# survives shell restarts) and sent to the shell.
if [ "$event" = "PostToolUse" ]; then
    mkdir -p "$run/tasks" && chmod 700 "$run"
    tasks=$(printf '%s' "$input" | perl -MJSON::PP -CS -e '
        local $/; my $d = eval { JSON::PP->new->decode(<STDIN>) } or exit 0;
        my ($file) = @ARGV;
        my $cur = { cwd => "", items => [] };
        if (open my $f, "<", $file) { $cur = eval { JSON::PP->new->decode(<$f>) } // $cur; close $f }
        my $items = $cur->{items};
        my $in = $d->{tool_input} // {}; my $tool = $d->{tool_name} // "";
        my $cut = sub { my $s = shift // ""; $s =~ s/\s+/ /g; length($s) > 120 ? substr($s, 0, 120) . "…" : $s };
        if ($tool eq "TodoWrite") {
            $items = [ map { { id => "" . ($_ + 1), text => $cut->($in->{todos}[$_]{content}),
                active => $cut->($in->{todos}[$_]{activeForm} // $in->{todos}[$_]{content}),
                status => $in->{todos}[$_]{status} // "pending" } } 0 .. $#{ $in->{todos} // [] } ];
        } elsif ($tool eq "TaskCreate") {
            my $r = $d->{tool_response}; my $id;
            $id = $r->{task}{id} // $r->{id} if ref $r eq "HASH";
            ($id) = (ref $r ? JSON::PP->new->encode($r) : $r // "") =~ /#?(\d+)/ unless defined $id;
            $id //= scalar(@$items) + 1;
            push @$items, { id => "$id", text => $cut->($in->{subject}), active => $cut->($in->{activeForm} // $in->{subject}), status => "pending" };
        } elsif ($tool eq "TaskUpdate") {
            for my $t (@$items) {
                next unless $t->{id} eq ($in->{taskId} // "");
                $t->{status} = $in->{status} if $in->{status};
                $t->{text} = $cut->($in->{subject}) if $in->{subject};
                $t->{active} = $cut->($in->{activeForm}) if $in->{activeForm};
            }
            $items = [ grep { ($_->{status} // "") ne "deleted" } @$items ];
        } else { exit 0 }
        $items = [ @$items[0 .. ($#$items < 49 ? $#$items : 49)] ];
        my $out = JSON::PP->new->canonical->encode({ cwd => $d->{cwd} // $cur->{cwd}, items => $items });
        open my $o, ">", "$file.tmp" or exit 0; print $o $out; close $o; rename "$file.tmp", $file;
        print $out;
    ' "$run/tasks/$session.json")
    [ -n "$tasks" ] && qs -p "$shell" ipc call agents tasks "$session" "$tasks" >/dev/null 2>&1
    exit 0
fi
[ "$event" = "SessionEnd" ] && rm -f "$run/tasks/$session.json"


# the session's state also lives in a file, so the shell can rebuild the pill after a
# restart (and events while it was down aren't lost): present = working
state="${XDG_RUNTIME_DIR:-/tmp}/shell-agents/sessions"
mkdir -p "$state" && chmod 700 "$(dirname "$state")"
if [ "$event" = "UserPromptSubmit" ]; then
    date +%s > "$state/$session"
else
    rm -f "$state/$session"
fi

text=""
[ "$event" = "Stop" ] && text=$(field message)
qs -p "$shell" ipc call agents event "$event" "$session" "$text" >/dev/null 2>&1
exit 0
