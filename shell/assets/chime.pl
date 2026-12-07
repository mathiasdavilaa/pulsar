#!/usr/bin/env perl
# The shell's sounds, synthesized (mono 16-bit 44.1 kHz WAV): soft sines through a
# one-pole low-pass, so they stay muffled and never bright.
#   perl chime.pl timer  timer-done.wav    two low notes falling, twice (~2.6 s)
#   perl chime.pl notify notify.wav        two quick soft taps rising (~0.45 s)
#   perl chime.pl reminder reminder.wav    a soft rising C–E–G arpeggio (~1.1 s)
use strict; use warnings;
my ($preset, $out) = @ARGV;
die "usage: chime.pl timer|notify|reminder out.wav\n" unless $preset && $out;
my $sr = 44100;
my $PI = 3.14159265358979;

# per preset: length (s), each note's length and the tail fade (s), notes [start s, freq Hz, peak], decay rate, low-pass Hz,
# attack (s), octave whisper and how fast it fades
my %presets = (
    timer => {
        len => 2.6, noteLen => 1.1, fade => 0.2, decay => 4.2, lowpass => 1200, attack => 0.025, octave => 0.12, octDecay => 8,
        notes => [[0.00, 261.6, 0.32], [0.30, 196.0, 0.30], [1.20, 261.6, 0.24], [1.50, 196.0, 0.22]],
    },
    notify => {
        len => 0.45, noteLen => 0.45, fade => 0.08, decay => 11.0, lowpass => 950, attack => 0.008, octave => 0.06, octDecay => 22,
        notes => [[0.00, 392.0, 0.20], [0.07, 523.3, 0.17]],
    },
    reminder => {
        len => 1.15, noteLen => 1.0, fade => 0.15, decay => 6.0, lowpass => 1000, attack => 0.012, octave => 0.08, octDecay => 14,
        notes => [[0.00, 261.6, 0.17], [0.12, 329.6, 0.16], [0.24, 392.0, 0.17]],
    },
);
my $p = $presets{$preset} or die "unknown preset: $preset\n";

my $n = int($sr * $p->{len});
my @buf = (0) x $n;
for my $note (@{ $p->{notes} }) {
    my ($t0, $f, $amp) = @$note;
    my $s0 = int($t0 * $sr);
    for my $i (0 .. int($p->{noteLen} * $sr)) {
        last if $s0 + $i >= $n;
        my $t = $i / $sr;
        my $attack = $t < $p->{attack} ? sin($PI / 2 * $t / $p->{attack}) : 1; # no click
        my $env = $attack * exp(-$t * $p->{decay});
        my $v = sin(2 * $PI * $f * $t) + $p->{octave} * sin(4 * $PI * $f * $t) * exp(-$t * $p->{octDecay});
        $buf[$s0 + $i] += $amp * $env * $v;
    }
}
# one-pole low-pass to take the edge off
my $a = exp(-2 * $PI * $p->{lowpass} / $sr); my $y = 0;
for my $k (0 .. $n - 1) { $y = (1 - $a) * $buf[$k] + $a * $y; $buf[$k] = $y; }
# fade the tail
my $fade = int($p->{fade} * $sr);
for my $k ($n - $fade .. $n - 1) { $buf[$k] *= ($n - 1 - $k) / $fade; }

my $data = pack("s<*", map { my $s = int($_ * 32767); $s > 32767 ? 32767 : $s < -32768 ? -32768 : $s } @buf);
open(my $fh, ">:raw", $out) or die $!;
print $fh "RIFF", pack("V", 36 + length $data), "WAVE";
print $fh "fmt ", pack("VvvVVvv", 16, 1, 1, $sr, $sr * 2, 2, 16);
print $fh "data", pack("V", length $data), $data;
close $fh;
