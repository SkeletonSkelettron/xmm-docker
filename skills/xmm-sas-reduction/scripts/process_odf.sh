#!/usr/bin/env bash
# Usage: process_odf.sh LOGDIR ODFDIR [ODFDIR...]
# Expects heainit + setsas already done in the calling shell.
# For each ODF folder: cifbuild, then odfingest (skipped if cifbuild fails).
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
    echo "export SAS_ODF=$dir"
    export SAS_ODF=$dir
    run "$obs" cifbuild || continue
    echo "export SAS_CCF=$dir/ccf.cif"
    export SAS_CCF=$dir/ccf.cif
    run "$obs" odfingest
done

printf '\n\e[1;33m===== DONE =====\e[0m\n'
cat "$status"
echo ALL_FINISHED >> "$status"
