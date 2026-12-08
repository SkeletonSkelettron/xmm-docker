#!/usr/bin/env bash
# Usage: unpack_odf.sh DATADIR
# Unpacks every DATADIR/<obsid>.tar.gz (XMM-Newton ODF download) into its own folder DATADIR/<obsid>/,
# then the inner <rev>_<obsid>.TAR that holds the actual ODF files, into the same folder.
# Folders that already contain a *SUM.ASC are skipped. Prints one OK/SKIP/FAILED line per archive.
data=$1
shopt -s nullglob
archives=("$data"/*.tar.gz)
[ ${#archives[@]} -gt 0 ] || { echo "no .tar.gz files in $data" >&2; exit 1; }

for a in "${archives[@]}"; do
    d=${a%.tar.gz}; obs=$(basename "$d")
    sum=("$d"/*SUM.ASC)
    if [ ${#sum[@]} -gt 0 ]; then echo "$obs SKIP (already unpacked)"; continue; fi
    ok=1
    mkdir -p "$d" && tar xzf "$a" -C "$d" || ok=0
    for t in "$d"/*.TAR; do [ "$ok" = 1 ] && { tar xf "$t" -C "$d" || ok=0; }; done
    if [ "$ok" = 1 ]; then echo "$obs OK $(ls "$d" | wc -l) files"; else echo "$obs FAILED"; fi
done
