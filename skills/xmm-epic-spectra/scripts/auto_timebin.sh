#!/usr/bin/env bash
# Usage: auto_timebin.sh SRCCOUNTS BKGCOUNTS AREARATIO EVENTFILE [OUTFILE]
# Chooses the light-curve bin (s) for one observation: the shortest multiple of 10 s that holds on average at least
# 20 background-subtracted source counts per fully exposed bin. This is the rule of the XMM catalogues: SAS esources
# takes 18 counts for pn, 4XMM 20, because chi-squared is inaccurate below about 10-20 counts per bin.
# SRCCOUNTS, BKGCOUNTS: count curves (evselect with makeratecolumn=no) of the src and bkg circles from the filtered
# EVENTFILE, with the light-curve expressions; AREARATIO = src area / bkg area. The time is ONTIME of EVENTFILE.
# A source with fewer than 20 net counts gets one bin over the whole exposure, with a note.
# Prints the numbers and, as the last line, "auto_timebin:- LC_TIMEBIN=... ended: <date>". OUTFILE gets the bin.
# Needs HEASoft (ftlist) initialised.
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
src=$1 bkg=$2 ratio=$3 evt=$4 out=$5
[ -r "$src" ] && [ -r "$bkg" ] && [ -n "$ratio" ] && [ -r "$evt" ] || {
    echo "usage: auto_timebin.sh SRCCOUNTS BKGCOUNTS AREARATIO EVENTFILE [OUTFILE]" >&2; exit 2; }
. "$here/ftenv.sh"
counts() { ftlist "$1[RATE]" T columns=COUNTS rownum=no colheader=no < /dev/null | awk '$1 ~ /^[0-9]/ {s += $1; n++} END {if (n) print s + 0}'; }
key() { ftlist "$1" K include="$2" < /dev/null | awk -v k="$2" '{n = substr($0, 1, 8); gsub(/ /, "", n)} n == k {sub(/^[^=]*= */, ""); sub(/ *\/.*/, ""); print; exit}'; }
awk -v s="$(counts "$src")" -v b="$(counts "$bkg")" -v a="$ratio" -v t="$(key "$evt[EVENTS]" ONTIME)" \
    -v t0="$(key "$src[RATE]" TSTART)" -v t1="$(key "$src[RATE]" TSTOP)" -v out="$out" -v now="$(date '+%Y-%m-%dT%H:%M:%S')" '
    function up10(x) { return (x > int(x / 10) * 10) ? int(x / 10) * 10 + 10 : int(x / 10) * 10 }
    BEGIN {
        if (s == "" || b == "" || t + 0 <= 0 || t1 - t0 <= 0) {print "** auto_timebin: error (noCounts), no usable COUNTS, ONTIME or times"; exit 1}
        min = 20; net = s - a * b; span = up10(t1 - t0)
        printf "%d counts in the src circle, %.1f of them background; %.1f net counts in %.0f s of good time\n", s, a * b, net, t
        bin = (net >= min ? up10(min * t / net) : span); if (bin > span) bin = span
        if (net < min) printf "note: fewer than %d net counts, so the light curve is one bin over the whole exposure\n", min
        else if (net < 5 * min) printf "note: only about %d bins of %d counts are possible\n", int(net / min), min
        if (out != "") print bin > out
        printf "auto_timebin:- LC_TIMEBIN=%d s for %d net counts per bin ended: %s\n", bin, min, now
    }'
