#!/usr/bin/env bash
# Usage: process_epic.sh LOGDIR ODFDIR [ODFDIR...]
# Expects heainit + setsas already done in the calling shell.
# For each folder (already through cifbuild/odfingest): emproc, then epproc.
set -o pipefail

logdir=$1; shift
mkdir -p "$logdir"
status=$logdir/status.txt
: > "$status"

run() {  # run OBS TASK -- prints the command, tees output, records rc + last line
    local obs=$1 task=$2 log=$logdir/$1_$2.log rc
    printf '\n\e[1;32m%s\e[0m \e[1;34m%s\e[0m λ %s\n' "$obs" "$(pwd)" "$task"
    "$task" 2>&1 | tee "$log"
    rc=${PIPESTATUS[0]}
    printf '%s %s rc=%s | %s\n' "$obs" "$task" "$rc" "$(grep -v '^\s*$' "$log" | tail -n 1)" >> "$status"
    return "$rc"
}

for dir in "$@"; do
    obs=$(basename "$dir")
    cd "$dir" || { echo "$obs cd FAILED" >> "$status"; continue; }
    printf '\n\e[1;33m===== %s =====\e[0m\n' "$obs"
    sum=$(ls -1 *SUM.SAS 2>/dev/null)
    [ -n "$sum" ] || { echo "$obs no SUM.SAS FAILED" >> "$status"; continue; }
    echo "export SAS_CCF=$(pwd)/ccf.cif"
    export SAS_CCF=$(pwd)/ccf.cif
    echo "export SAS_ODF=$(pwd)/$sum"
    export SAS_ODF=$(pwd)/$sum
    run "$obs" emproc
    run "$obs" epproc
done

printf '\n\e[1;33m===== DONE =====\e[0m\n'
cat "$status"
echo ALL_FINISHED >> "$status"
