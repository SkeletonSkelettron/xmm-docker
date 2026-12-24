#!/usr/bin/env bash
# Usage: trash_outputs.sh [--move] [--any-age] DATADIR [OBSID...]
# Lists the files epic_spec.sh writes in the given observation folders (default: all [0-9]* folders): for every
# exposure prefix (pn, mos1, mos1u, mos2, mos2u) <prefix>_evt_<obsid>.fits ... <prefix>_<obsid>.ds, and
# sasvers_<obsid>.read, lc_timebin_<obsid>.txt; only those newer than DATADIR/epic_spec.conf, i.e. made by the last run (--any-age: from
# any run). Region files and SAS products are never touched.
# --move sends them to the desktop trash (gio, kioclient5 or trash-put), never rm. Ask the user first.
move=no age=new
while [[ $1 == --* ]]; do
    case $1 in --move) move=yes ;; --any-age) age=any ;; *) echo "unknown option $1" >&2; exit 2 ;; esac
    shift
done
data=$(cd "${1:?usage: trash_outputs.sh [--move] [--any-age] DATADIR [OBSID...]}" && pwd); shift
conf=$data/epic_spec.conf
[ "$age" = any ] || [ -e "$conf" ] || { echo "$conf missing; use --any-age" >&2; exit 1; }
names="sasvers_@.read lc_timebin_@.txt"   # @ = the ObsID (folder name)
for p in pn mos1 mos1u mos2 mos2u; do
    for n in evt bkgrate bkggti flt_evt bkgrate_flt src_lc bkg_lc lc_corr spec bkg_spec; do names+=" ${p}_${n}_@.fits"; done
    names+=" ${p}_threshold_@.txt ${p}_@.rmf ${p}_@.arf ${p}_@.ds"
done

obs=("$@")
if [ ${#obs[@]} -eq 0 ]; then for d in "$data"/[0-9]*/; do obs+=("$(basename "$d")"); done; fi
files=()
for o in "${obs[@]}"; do
    n=0
    for f in $names; do
        p=$data/$o/${f//@/$o}
        [ -f "$p" ] || continue
        [ "$age" = any ] || [ "$p" -nt "$conf" ] || continue
        files+=("$p"); n=$((n + 1))
    done
    [ $n -gt 0 ] && echo "$o: $n files"
done
[ ${#files[@]} -gt 0 ] || { echo "nothing to remove"; exit 0; }
echo "total: ${#files[@]} files, $(du -ch "${files[@]}" | tail -n 1 | cut -f1)"
[ "$move" = yes ] || { echo "(listing only; add --move to send them to the trash)"; exit 0; }

if command -v gio >/dev/null; then
    gio trash -- "${files[@]}"
elif command -v kioclient5 >/dev/null; then
    urls=(); for p in "${files[@]}"; do urls+=("file://$p"); done
    kioclient5 --noninteractive move "${urls[@]}" trash:/
elif command -v trash-put >/dev/null; then
    trash-put -- "${files[@]}"
else
    echo "no trash tool (gio, kioclient5, trash-put) found; nothing moved" >&2; exit 1
fi
rc=$?
left=0; for p in "${files[@]}"; do [ -e "$p" ] && left=$((left + 1)); done
echo "moved to trash: $(( ${#files[@]} - left )), still in place: $left"
[ $rc -eq 0 ] && [ $left -eq 0 ]
