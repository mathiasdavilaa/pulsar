#!/bin/sh
# Claude Code PermissionRequest hook: shows the request in the shell's island and
# waits (up to 5 min) for the user to click Allow or Deny there (for a question, to
# pick its answers). It never decides by itself: "Terminal", a timeout, or the
# shell not running all print nothing, and Claude Code then asks in the terminal as
# usual.
#   ~/.claude/settings.json → hooks.PermissionRequest: this script, "timeout": 330
shell="$(cd "$(dirname "$0")/.." && pwd)"
dir="${XDG_RUNTIME_DIR:-/tmp}/shell-agents"
id="$(date +%s%N)-$$"
mkdir -p "$dir" && chmod 700 "$dir"

input=$(cat)

# this process's ancestors (Claude Code, the shell, the terminal…): the island's
# Terminal button finds the session's window among them
pids=""
p=$$
n=0
while [ -n "$p" ] && [ "$p" -gt 1 ] && [ $n -lt 24 ]; do
    pids="$pids${pids:+,}$p"
    p=$(sed 's/.*) //' "/proc/$p/stat" 2>/dev/null | cut -d' ' -f2)
    n=$((n + 1))
done

# { id, session, tool, input, cwd, pids } for the island; long strings are cut short
req=$(printf '%s' "$input" | perl -MJSON::PP -e '
    local $/; my $d = eval { JSON::PP->new->decode(<STDIN>) } or exit 1;
    sub cut { my $v = shift; if (ref $v eq "HASH") { return { map { $_ => cut($v->{$_}) } keys %$v } }
              if (ref $v eq "ARRAY") { return [ map { cut($_) } @$v[0 .. ($#$v < 20 ? $#$v : 19)] ] }
              return defined $v && length($v) > 4000 ? substr($v, 0, 4000) . "\x{2026}" : $v }
    print JSON::PP->new->encode({ id => $ARGV[0], session => $d->{session_id} // "", tool => $d->{tool_name} // "",
        input => cut($d->{tool_input} // {}), cwd => $d->{cwd} // "", pids => $ARGV[1] // "" });
' "$id" "$pids") || exit 0

# the request also waits in a file, so a shell restarted meanwhile brings the card back
printf '%s\n' "$req" > "$dir/$id.req"

# the shell isn't running (or can't be reached): leave it to the terminal
if ! qs -p "$shell" ipc call agents ask "$req" >/dev/null 2>&1; then
    rm -f "$dir/$id.req"
    exit 0
fi

cleanup() {
    qs -p "$shell" ipc call agents withdraw "$id" >/dev/null 2>&1
    rm -f "$dir/$id.answer" "$dir/$id.req"
}
trap cleanup EXIT
trap 'exit 0' INT TERM HUP

i=0
while [ "$i" -lt 1200 ]; do # 1200 × 0.25 s = 5 min
    if [ -f "$dir/$id.answer" ]; then
        case "$(cat "$dir/$id.answer")" in
        allow) printf '%s\n' '{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}' ;;
        # answers to a question (AskUserQuestion), picked in the island: allowed with
        # them filled in, as Claude Code's own question prompt does
        "{"*) printf '%s' "$input" | perl -MJSON::PP -CSA -e '
            local $/; my $d = eval { JSON::PP->new->decode(<STDIN>) } or exit 0;
            my $a = eval { JSON::PP->new->decode($ARGV[0]) } or exit 0;
            ref $a->{answers} eq "HASH" or exit 0;
            my $in = { %{ $d->{tool_input} // {} }, answers => $a->{answers} };
            print JSON::PP->new->canonical->encode({ hookSpecificOutput => { hookEventName => "PermissionRequest",
                decision => { behavior => "allow", updatedInput => $in } } }), "\n";
        ' "$(cat "$dir/$id.answer")" ;;
        deny) printf '%s\n' '{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"deny","message":"Denied from the desktop shell."}}}' ;;
        esac
        exit 0
    fi
    sleep 0.25
    i=$((i + 1))
done
exit 0
