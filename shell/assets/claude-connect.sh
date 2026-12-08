#!/bin/sh
# Connects (or disconnects) Claude Code to the shell: adds to ~/.claude/settings.json
# the hooks behind the agent pill and the island's permission card, plus (only when
# none is set) a status line that feeds the plan usage, or removes them. Run by the agents panel's Connect / Disconnect buttons.
#   claude-connect.sh connect | disconnect | status
# - connect: backs settings.json up once (settings.json.before-shell) and merges the hooks
#   in; running it again changes nothing.
# - disconnect: removes only the hooks pointing at this shell's scripts.
#   Both also drop the entries of any other Pulsar copy (only one may own them).
# - status: prints "connected" or "disconnected".
# Note: the file is rewritten as JSON, so key order and formatting change
# (the content is kept; the backup has the original).
assets="$(cd "$(dirname "$0")" && pwd)"
dir="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
settings="$dir/settings.json"
mode="${1:-status}"

if [ "$mode" = "status" ]; then
    grep -q "$assets/agent-hook.sh" "$settings" 2>/dev/null && echo connected || echo disconnected
    exit 0
fi

mkdir -p "$dir"
# one backup of the file as it was before the shell first touched it
[ -f "$settings" ] && [ ! -f "$settings.before-shell" ] && cp -p "$settings" "$settings.before-shell"

perl -MJSON::PP -e '
    my ($file, $mode, $hook, $perm, $sl) = @ARGV;
    my $d = {};
    if (-s $file) {
        open my $f, "<", $file or die "cannot read $file\n";
        local $/; $d = JSON::PP->new->relaxed->decode(<$f>);
    }
    my $h = ($d->{hooks} //= {});
    # Ours: the agent scripts of any Pulsar, wherever that copy lives (this one, a test
    # folder since deleted, an older Nix store path, a development checkout). Only
    # one Pulsar may own the hooks, or Claude Code would run them twice (a
    # permission request asked twice); whichever connects last owns them.
    my $pulsar = sub { ($_[0] // "") =~ m{/assets/agent-(?:hook|permission|statusline)\.sh$} };
    my $ours = sub { my $c = $_[0]{command} // ""; $c eq $hook || $c eq $perm || $pulsar->($c) };
    # drop our hooks everywhere (also what makes connect idempotent)
    for my $ev (keys %$h) {
        $h->{$ev} = [ grep { @{ $_->{hooks} // [] } }
                      map { $_->{hooks} = [ grep { !$ours->($_) } @{ $_->{hooks} // [] } ]; $_ } @{ $h->{$ev} } ];
        delete $h->{$ev} unless @{ $h->{$ev} };
    }
    # the status line feeds the panel plan usage; only ours is ever touched
    delete $d->{statusLine} if ref $d->{statusLine} eq "HASH" && ($pulsar->($d->{statusLine}{command}));
    if ($mode eq "connect") {
        $d->{statusLine} //= { type => "command", command => $sl };
        my $cmd = sub { { type => "command", command => $_[0], ($_[1] ? (timeout => $_[1]) : ()) } };
        push @{ $h->{UserPromptSubmit} }, { hooks => [ $cmd->($hook) ] };
        push @{ $h->{Stop} },             { hooks => [ $cmd->($hook) ] };
        push @{ $h->{StopFailure} },      { hooks => [ $cmd->($hook) ] };
        push @{ $h->{SessionEnd} },       { hooks => [ $cmd->($hook, 5) ] };
        push @{ $h->{PostToolUse} },      { matcher => "TodoWrite|TaskCreate|TaskUpdate", hooks => [ $cmd->($hook) ] };
        # what it is doing now, for the pill (the script answers at once, sending in the background)
        push @{ $h->{PreToolUse} },       { matcher => "*", hooks => [ $cmd->($hook, 5) ] };
        push @{ $h->{PermissionRequest} }, { matcher => "*", hooks => [ $cmd->($perm, 330) ] };
    }
    delete $d->{hooks} unless %$h;
    open my $o, ">", "$file.tmp" or die "cannot write $file\n";
    print $o JSON::PP->new->pretty->canonical->encode($d);
    close $o;
    rename "$file.tmp", $file or die "cannot replace $file\n";
' "$settings" "$mode" "$assets/agent-hook.sh" "$assets/agent-permission.sh" "$assets/agent-statusline.sh" || exit 1

"$0" status
