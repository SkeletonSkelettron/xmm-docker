#!/usr/bin/env bash
# Usage: install_regions.sh AUTODIR DATADIR
# Copies the automatic regions AUTODIR/<obsid>/<inst>_{src,bkg}_<obsid>.reg into DATADIR/<obsid>/ as the working
# region files (green, the ds9 default colour), for the user to review and for later extraction scripts.
# Never overwrites a file that is already there, e.g. hand-made regions. Prints one line per folder.
auto=$(cd "$1" && pwd); data=$(cd "$2" && pwd)
shopt -s nullglob
for d in "$auto"/[0-9]*/; do
    obs=$(basename "$d"); new=0 kept=0
    [ -d "$data/$obs" ] || { echo "$obs: no such folder in $data"; continue; }
    for r in "$d"*.reg; do
        t=$data/$obs/$(basename "$r")
        if [ -e "$t" ]; then kept=$((kept + 1)); else sed 's/^global color=cyan /global color=green /' "$r" > "$t" && new=$((new + 1)); fi
    done
    msg="$obs: $new installed"; [ $kept -gt 0 ] && msg+=", $kept already there (kept)"
    echo "$msg"
done
