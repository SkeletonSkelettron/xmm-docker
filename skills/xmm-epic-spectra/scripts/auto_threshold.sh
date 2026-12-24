#!/usr/bin/env bash
# Usage: auto_threshold.sh RATEFILE TIMEBIN [OUTFILE]
# Chooses the background THRESHOLD (counts/s) for one exposure from its own high-energy rate curve, as made by
# evselect with timebinsize=TIMEBIN (s):
#   1. SAS bkgoptrate: the cut with the best signal-to-noise for a constant source;
#   2. but never below quiet level + 3 sigma (Poisson, for one time bin), where the quiet level is the mean rate of
#      the bins that bkgoptrate keeps. In curves with only a few counts per bin (pn Small Window: ~2) bkgoptrate
#      alone cuts bins that are high only by chance; for well-filled bins this limit lies below its value.
# So THRESHOLD = max(1, 2). It depends on the PATTERN selection of the curve, unlike a fixed number.
# Prints the numbers and, as the last line, "auto_threshold:- THRESHOLD=... ended: <date>". OUTFILE gets
# "THRESHOLD auto". The rate file is only read. Exit status 1 if no threshold was found: set a number instead.
# Needs SAS (bkgoptrate) and HEASoft (ftlist) initialised.
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
file=$1 dt=$2 out=$3
[ -r "$file" ] && [ -n "$dt" ] || { echo "usage: auto_threshold.sh RATEFILE TIMEBIN [OUTFILE]" >&2; exit 2; }

msg=$(bkgoptrate tssettabname="$file:RATE" 2>&1); rc=$?
printf '%s\n' "$msg"
opt=$(printf '%s\n' "$msg" | grep -xE '[[:space:]]*[0-9.]+(E[+-]?[0-9]+)?[[:space:]]*' | tail -n 1 | tr -d '[:space:]')
if [ "$rc" != 0 ] || [ -z "$opt" ]; then
    echo "** auto_threshold: error (noThreshold), bkgoptrate found no optimum for $file; set THRESHOLD to a number"
    exit 1
fi

(. "$here/ftenv.sh"; ftlist "$file[RATE]" T columns=RATE rownum=no colheader=no < /dev/null) |
    awk -v opt="$opt" -v dt="$dt" -v out="$out" -v now="$(date '+%Y-%m-%dT%H:%M:%S')" '
    $1 ~ /^[0-9.]/ {r[++n] = $1 + 0; if ($1 <= opt + 0) {s += $1; k++}}
    END {
        if (!k) {print "** auto_threshold: error (noBins), no usable RATE values"; exit 1}
        q = s / k; lim = q + 3 * sqrt(q / dt)
        thr = opt + 0; if (lim > thr) thr = lim
        for (i = 1; i <= n; i++) if (r[i] <= thr) m++
        printf "bkgoptrate optimum %.5f counts/s; quiet level %.5f, + 3 sigma of a %g s bin = %.5f\n", opt, q, dt, lim
        if (m < n / 2) printf "note: only %d of %d bins are kept (%.0f%%); most of this exposure is above the threshold\n", m, n, 100 * m / n
        if (out != "") printf "%.5f auto\n", thr > out
        printf "auto_threshold:- THRESHOLD=%.5f keeps %d of %d bins (%.0f%%) ended: %s\n", thr, m, n, 100 * m / n, now
    }'
