#!/bin/sh
# Asks Anthropic for the signed-in Claude account's plan usage (what /usage shows),
# with the login Claude Code keeps in ~/.claude/.credentials.json. Always prints
# one JSON line:
#   {"plan": "<subscription>", "usage": <the endpoint's JSON>}        on success
#   {"error": "<reason>", "status": <http code>, "retryAfter": <s>}   otherwise
# (reasons: no-login, rate-limited, unauthorized — an expired token, which Claude
# Code refreshes on its next run; this never touches the refresh token —, http,
# network). The access token goes to curl on stdin, never on a command line.
cred="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/.credentials.json"
fail() { printf '{"error":"%s","status":%s,"retryAfter":%s}\n' "$1" "${2:-0}" "${3:-0}"; exit 0; }
[ -r "$cred" ] || fail no-login
field() {
    perl -MJSON::PP -e 'local $/; open my $f, "<", $ARGV[0] or exit 1; my $d = eval { JSON::PP->new->decode(<$f>) } or exit 1; print $d->{claudeAiOauth}{$ARGV[1]} // ""' "$cred" "$1"
}
tmp=$(mktemp -d) || fail network
trap 'rm -rf "$tmp"' EXIT
code=$(printf 'Authorization: Bearer %s\n' "$(field accessToken)" |
    curl -s --max-time 15 -H @- -H 'anthropic-beta: oauth-2025-04-20' -H 'Accept: application/json' \
        -D "$tmp/headers" -o "$tmp/body" -w '%{http_code}' https://api.anthropic.com/api/oauth/usage) || fail network
retry=$(tr -d '\r' < "$tmp/headers" | awk 'tolower($1) == "retry-after:" { print $2 + 0 }' | head -1)
case "$code" in
200) printf '{"plan":"%s","usage":%s}\n' "$(field subscriptionType)" "$(cat "$tmp/body")" ;;
429) fail rate-limited 429 "${retry:-0}" ;;
401 | 403) fail unauthorized "$code" ;;
*) fail http "$code" "${retry:-0}" ;;
esac
