#!/bin/sh
# Claude Code hook for UserPromptSubmit / Stop / StopFailure / SessionEnd (and
# PostToolUse on the task tools: the task list for the progress view; PreToolUse:
# what it's doing right now): tells the shell's island whether the agent is working
# (the pill says what it does), and, when it stops, the first line of its last
# message. Each event also carries the session's folder and this process's
# ancestors, so the shell can tell which terminal window the session runs in (to go
# back to it, and to stay quiet while you're looking at it).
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
        if ($k eq "info") { print JSON::PP->new->canonical->encode({ cwd => $d->{cwd} // "", pids => $ARGV[1] // "" }); exit 0 }
        # what a tool call is doing, in a few words ("Editing Island.qml")
        if ($k eq "activity") {
            my $t = $d->{tool_name} // ""; my $i = $d->{tool_input} // {};
            my $base = sub { my $p = shift // ""; $p =~ s{.*/}{}; $p };
            my $cut = sub { my $s = shift // ""; $s =~ s/\s+/ /g; $s =~ s/^\s+|\s+$//g; length($s) > 60 ? substr($s, 0, 60) . "\x{2026}" : $s };
            # the program a shell command runs: past VAR=value, cd, env -u X, sudo and the like
            my $prog = sub {
                for my $seg (split /\s*(?:&&|\|\||;|\||\n)\s*/, shift // "") {
                    my @w = split /\s+/, $seg; shift @w while @w && $w[0] eq "";
                    while (@w) {
                        if ($w[0] =~ /^\w+=/ || $w[0] =~ /^(sudo|time|exec|nohup|setsid|command|builtin)$/) { shift @w; next }
                        if ($w[0] eq "env") { shift @w; while (@w && ($w[0] =~ /^-/ || $w[0] =~ /^\w+=/)) { my $f = shift @w; shift @w if $f eq "-u" } next }
                        last;
                    }
                    next if !@w || $w[0] =~ /^(cd|pushd|popd|export|set|source|\.|true|:|\(|\{)$/;
                    (my $p = $w[0]) =~ s{.*/}{}; $p =~ s/^[("\x27]+//;
                    return $p if length $p;
                }
                return "";
            };
            my $a = $t =~ /^(Edit|MultiEdit|Write|NotebookEdit)$/ ? "Editing " . $base->($i->{file_path} // $i->{notebook_path})
                : $t eq "Read" ? "Reading " . $base->($i->{file_path})
                : $t eq "Bash" ? ($i->{description} ? $cut->($i->{description}) : ($prog->($i->{command}) ne "" ? "Running " . $cut->($prog->($i->{command})) : "Running a command"))
                : $t =~ /^(Grep|Glob)$/ ? "Searching the code"
                : $t eq "WebSearch" ? "Searching the web"
                : $t eq "WebFetch" ? "Reading " . (($i->{url} // "") =~ m{//([^/]+)} ? $1 : "a page")
                : $t =~ /^(Task|Agent)$/ ? "Delegating" . ($i->{description} ? ": " . $cut->($i->{description}) : "")
                : $t =~ /^mcp__([^_]+(?:_[^_]+)*)__/ ? "Using " . $1
                : "";
            print $a; exit 0;
        }
        # the first meaningful line of the last message (headings skipped while there is
        # prose), markdown stripped, short
        my $m = $d->{last_assistant_message} // ""; $m = $m->{text} // "" if ref $m eq "HASH";
        my @lines = split /\n/, $m;
        my @prose = grep { /\S/ && !/^\s*#/ } @lines;
        for my $l (@prose ? @prose : @lines) {
            $l =~ s/^\s*(?:[#>*+-]+|\d+\.)\s*//; $l =~ s/[`*_]+//g; $l =~ s/\s+/ /g; $l =~ s/^\s+|\s+$//g;
            next unless length $l;
            print length($l) > 140 ? substr($l, 0, 140) . "\x{2026}" : $l; last;
        }
    ' "$1" "$2"
}
event=$(field event)
[ -n "$event" ] || exit 0
session=$(field session)
run="${XDG_RUNTIME_DIR:-/tmp}/shell-agents"

# what it's doing now: sent in the background, so the tool call never waits on it
if [ "$event" = "PreToolUse" ]; then
    activity=$(field activity)
    [ -n "$activity" ] && qs -p "$shell" ipc call agents activity "$session" "$activity" >/dev/null 2>&1 </dev/null &
    exit 0
fi

# this process's ancestors (Claude Code, the shell, the terminal…): the shell finds
# the session's window among them
pids=""
p=$$
i=0
while [ -n "$p" ] && [ "$p" -gt 1 ] && [ $i -lt 24 ]; do
    pids="$pids${pids:+,}$p"
    p=$(sed 's/.*) //' "/proc/$p/stat" 2>/dev/null | cut -d' ' -f2)
    i=$((i + 1))
done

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
        my $cut = sub { my $s = shift // ""; $s =~ s/\s+/ /g; length($s) > 120 ? substr($s, 0, 120) . "\x{2026}" : $s };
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
qs -p "$shell" ipc call agents event "$event" "$session" "$text" "$(field info "$pids")" >/dev/null 2>&1
exit 0
