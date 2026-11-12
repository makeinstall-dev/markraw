#!/usr/bin/perl
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Checks the wording of the repo's prose (AGENTS.md, "Writing"): no selling
# adjectives, buzzword verbs, filler words, stock phrases or exclamations,
# outside code blocks and code spans. Covers every tracked or new Markdown
# file and the website's own text (website/data, content and layouts).
# Decision records are history and never rewritten, CHANGELOG.md comes from
# commit subjects, and the samples (README.md aside) reproduce GitHub's own
# example text and must match their screenshots, so those are left out.
#
# Run by scripts/check-docs.sh. Prints every hit as file:line, exits 1 if
# there was any.

use strict;
use warnings;

chdir((__FILE__ =~ m{^(.*)/scripts/[^/]+$}) ? $1 : '.') or die "check-tone: $!\n";

my @rules = (
    [qr/\b(seamless(ly)?|effortless(ly)?|powerful|robust(ly)?|blazing(ly)?|cutting-edge|game-chang(er|ing)|best-in-class|world-class|feature-rich|delightful(ly)?|elegant(ly)?|intuitive(ly)?|holistic(ally)?)\b/i,
        'an adjective that sells instead of saying what it does'],
    [qr/\b(leverag(e|es|ed|ing)|delv(e|es|ing)|supercharg(e|es|ed|ing)|empower(s|ed|ing)?|streamlin(e|es|ed|ing)|elevat(e|es|ed|ing))\b/i,
        'a buzzword verb: say what it does'],
    [qr/\b(simply|basically|essentially|easily|crucial(ly)?)\b/i,
        'a filler word: drop it'],
    [qr/\b(under the hood|out of the box|in a nutshell|worth noting|it's important to|let's|in today's)\b/i,
        'a stock phrase: say the thing'],
    [qr/(^|[.?:]\s+|^\s*[-*]\s+)note that\b/im,
        '"note that": state it'],
    [qr/[A-Za-z)]!(\s|$)/,
        'an exclamation'],
);

my @files = grep {
    (/\.md$/ || m{^website/(data|content|layouts)/})
        && !m{^docs/decisions/}
        && !m{(^|/)CHANGELOG\.md$}
        && !m{^Markraw/Resources/vendor/}
        && !m{^samples/(?!README\.md$)}
        && -f
} split /\n/, `git ls-files --cached --others --exclude-standard`;

# Blank a match, keeping its newlines so line numbers hold.
sub blank { my $s = shift; $s =~ s/[^\n]/ /g; $s }

my $hits = 0;
for my $file (@files) {
    open my $fh, '<:encoding(UTF-8)', $file or die "check-tone: $file: $!\n";
    local $/;
    my $text = <$fh>;
    close $fh;
    $text =~ s/^([ \t]*)(```+|~~~+)[^\n]*\n.*?^\1\2[^\n]*$/blank($&)/gmse;   # fenced code
    $text =~ s/`[^`\n]*`/blank($&)/ge;                                      # code spans
    $text =~ s/\{\{.*?\}\}/blank($&)/gse if $file =~ /\.html$/;             # template actions
    $text =~ s/<script\b.*?<\/script>/blank($&)/gsie if $file =~ /\.html$/;
    for my $rule (@rules) {
        my ($re, $why) = @$rule;
        while ($text =~ /$re/g) {
            my ($at, $what) = ($-[0], $&);
            my $line = 1 + (() = substr($text, 0, $at) =~ /\n/g);
            $what =~ s/^\s+|\s+$//g;
            print STDERR "check-docs: $file:$line: \"$what\": $why\n";
            $hits++;
        }
    }
}
exit($hits ? 1 : 0);
