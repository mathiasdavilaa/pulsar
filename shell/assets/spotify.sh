#!/bin/sh
# Pulsar's Spotify connection (services/Spotify.qml calls it). PKCE, the sign-in
# meant for apps on your own computer: no client secret, only the Client ID of the
# user's own Spotify app (developer.spotify.com/dashboard).
#   spotify.sh login  <client-id> <token-file>   sign in: opens the browser, listens on
#                                                127.0.0.1:8974 for the way back (only
#                                                while signing in, 3 min at most), saves
#                                                the tokens; prints {"ok":true} or {"error":…}
#   spotify.sh api    <token-file> <METHOD> <path> [json body]
#                                                calls https://api.spotify.com<path>,
#                                                renewing the token when it's (nearly)
#                                                expired; prints the HTTP status on the
#                                                first line, then the body
#   spotify.sh logout <token-file>               forgets the tokens
# The tokens live only in <token-file> (mode 600); they never go on a command line
# or into a log (curl reads its header and form data on stdin).
set -u
cmd="${1:-}"
[ -n "$cmd" ] && shift

case "$cmd" in
logout)
    rm -f -- "${1:?token file}"
    echo '{"ok":true}'
    exit 0
    ;;
login | api) ;;
*)
    echo "usage: spotify.sh login <client-id> <token-file> | api <token-file> <METHOD> <path> [body] | logout <token-file>" >&2
    exit 2
    ;;
esac

exec perl -MJSON::PP -MDigest::SHA=sha256 -MMIME::Base64 -MIO::Socket::INET -e '
use strict; use warnings;
my $port = 8974;
my $redirect = "http://127.0.0.1:$port/callback";
my $scopes = join " ", qw(user-read-private user-read-email user-read-playback-state user-modify-playback-state
    user-read-currently-playing user-read-recently-played user-top-read user-library-read user-library-modify
    playlist-read-private playlist-read-collaborative);
my $json = JSON::PP->new->canonical;
sub out { print $json->encode($_[0]), "\n"; exit($_[1] // 0) }
sub rnd { my ($n) = @_; my @c = ("A".."Z", "a".."z", 0..9); open my $r, "<", "/dev/urandom" or die; my $b; read $r, $b, $n; join "", map { $c[ord($_) % @c] } split //, $b }
sub enc { my $s = shift; $s =~ s/([^A-Za-z0-9\-._~])/sprintf("%%%02X", ord $1)/ge; $s }
sub dec { my $s = shift; $s =~ tr/+/ /; $s =~ s/%([0-9A-Fa-f]{2})/chr hex $1/ge; $s }
sub form { my %f = @_; join "&", map { "$_=" . enc($f{$_}) } sort keys %f }

# a POST of form data to the token endpoint, the data on stdin
sub token_post {
    my ($body) = @_;
    my $pid = open(my $c, "-|") // die "cannot fork\n";
    if (!$pid) {
        open STDIN, "<", \$body or die;
        exec "curl", "-sS", "--max-time", "20", "-X", "POST", "https://accounts.spotify.com/api/token",
            "-H", "Content-Type: application/x-www-form-urlencoded", "--data-binary", "\@-";
        exit 127;
    }
    local $/; my $r = <$c>; close $c;
    return eval { $json->decode($r // "") };
}
sub save {
    my ($file, $t) = @_;
    umask 077;
    open my $o, ">", "$file.tmp" or out({ error => "cannot write the token file" }, 1);
    print $o $json->encode($t); close $o;
    rename "$file.tmp", $file or out({ error => "cannot write the token file" }, 1);
}
sub load { my $f = shift; open my $i, "<", $f or return undef; local $/; my $t = eval { $json->decode(<$i>) }; return $t }

my $cmd = shift @ARGV;
if ($cmd eq "login") {
    my ($client, $file) = @ARGV;
    out({ error => "no Client ID" }, 1) unless $client && $client =~ /^[A-Za-z0-9]{16,64}$/;
    my $verifier = rnd(64);
    (my $challenge = MIME::Base64::encode_base64(sha256($verifier), "")) =~ tr{+/}{-_};
    $challenge =~ s/=+$//;
    my $state = rnd(24);
    my $srv = IO::Socket::INET->new(LocalAddr => "127.0.0.1", LocalPort => $port, Listen => 5, ReuseAddr => 1)
        or out({ error => "port $port is busy (another sign-in still waiting?)" }, 1);
    my $url = "https://accounts.spotify.com/authorize?" . form(response_type => "code", client_id => $client,
        scope => $scopes, redirect_uri => $redirect, code_challenge_method => "S256", code_challenge => $challenge, state => $state);
    if ($ENV{PULSAR_SPOTIFY_NO_BROWSER}) { print STDERR "$url\n" }
    elsif (!fork) { open STDOUT, ">", "/dev/null"; open STDERR, ">", "/dev/null"; exec "xdg-open", $url; exit 0 }
    local $SIG{ALRM} = sub { out({ error => "timed out waiting for the browser" }, 1) };
    alarm 180;
    while (my $c = $srv->accept) {
        my $line = <$c> // "";
        while (my $h = <$c>) { last if $h =~ /^\r?\n$/ }
        my ($path, $q) = $line =~ m{^GET (/[^ ?]*)\??(\S*)};
        if (!defined $path || $path ne "/callback") { print $c "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"; close $c; next }
        my %p = map { my ($k, $v) = split /=/, $_, 2; (dec($k // ""), dec($v // "")) } split /&/, ($q // "");
        my $ok = ($p{state} // "") eq $state && $p{code};
        my $msg = $ok ? "Pulsar is connected to Spotify. You can close this tab." : "Spotify sign-in didn\x27t finish" . ($p{error} ? " (" . ($p{error} =~ s{[^A-Za-z0-9_ .-]}{}gr) . ")" : "") . ". You can close this tab.";
        my $html = "<!doctype html><meta charset=utf-8><title>Pulsar</title><body style=\"background:#000;color:#e8e8e8;font:16px system-ui;display:grid;place-items:center;height:100vh;margin:0\"><p>$msg</p>";
        print $c "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: " . length($html) . "\r\nConnection: close\r\n\r\n$html";
        close $c;
        alarm 0;
        out({ error => $p{error} || "the answer didn\x27t match this sign-in" }, 1) unless $ok;
        my $t = token_post(form(grant_type => "authorization_code", code => $p{code}, redirect_uri => $redirect,
            client_id => $client, code_verifier => $verifier));
        out({ error => ($t && $t->{error_description}) || "Spotify didn\x27t give a token" }, 1) unless $t && $t->{access_token};
        save($file, { client_id => $client, access_token => $t->{access_token}, refresh_token => $t->{refresh_token},
            expires_at => time + ($t->{expires_in} // 3600), scope => $t->{scope} // "" });
        out({ ok => JSON::PP::true });
    }
    out({ error => "sign-in stopped" }, 1);
}

if ($cmd eq "api") {
    my ($file, $method, $path, $body) = @ARGV;
    my $t = load($file) or do { print "401\n{\"error\":\"not connected\"}\n"; exit 0 };
    my $refresh = sub {
        my $r = token_post(form(grant_type => "refresh_token", refresh_token => $t->{refresh_token} // "", client_id => $t->{client_id} // ""));
        return 0 unless $r && $r->{access_token};
        $t->{access_token} = $r->{access_token};
        $t->{refresh_token} = $r->{refresh_token} if $r->{refresh_token};
        $t->{expires_at} = time + ($r->{expires_in} // 3600);
        save($file, $t);
        return 1;
    };
    $refresh->() if ($t->{expires_at} // 0) < time + 60;
    my $call = sub {
        my $cfg = "header = \"Authorization: Bearer $t->{access_token}\"\n";
        my $pid = open(my $c, "-|") // die "cannot fork\n";
        if (!$pid) {
            open STDIN, "<", \$cfg or die;
            exec "curl", "-sS", "--max-time", "20", "-K", "-", "-X", $method, "-w", "\n%{http_code}",
                (defined $body && $body ne "" ? ("-H", "Content-Type: application/json", "--data-binary", $body) : ($method ne "GET" ? ("-H", "Content-Length: 0") : ())),
                "https://api.spotify.com$path";
            exit 127;
        }
        local $/; my $r = <$c> // ""; close $c;
        my ($resp, $code) = $r =~ /\A(.*)\n(\d{3})\z/s ? ($1, $2) : ($r, "000");
        return ($code, $resp);
    };
    my ($code, $resp) = $call->();
    ($code, $resp) = $call->() if $code eq "401" && $refresh->();
    print "$code\n$resp\n";
    exit 0;
}
' "$cmd" "$@"
