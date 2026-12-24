#!/usr/bin/env bash
# Usage: make_xspec.sh DATADIR [OBSID...]
# Writes XSPEC scripts that load the grouped spectra <prefix>_<obsid>.ds of the observation folders (default:
# every [0-9]* folder): DATADIR/xspec_all.xcm (every exposure), xspec_pn.xcm and xspec_mos.xcm (mos1, mos2 and
# the mos1u/mos2u unscheduled exposures). Each spectrum gets its own data group, so normalisations can differ
# between observations and instruments; link parameters in XSPEC to tie them. Before each "data" command the
# script cd's into the observation folder, so the BACKFILE/RESPFILE/ANCRFILE names that specgroup wrote into
# the .ds header (background, RMF, ARF) are found. Run with: xspec - DATADIR/xspec_all.xcm (or "@file" inside
# XSPEC). Energy range and plot settings are Tcl variables at the top of each file.
data=$(cd "${1:?usage: make_xspec.sh DATADIR [OBSID...]}" && pwd); shift
obs=("$@")
if [ ${#obs[@]} -eq 0 ]; then for d in "$data"/[0-9]*/; do obs+=("$(basename "$d")"); done; fi

write() {  # write NAME PREFIX... -- one .xcm with the spectra of these prefixes
    local name=$1 out=$data/xspec_$1.xcm n=0 o p list=; shift
    for o in "${obs[@]}"; do
        for p in "$@"; do
            [ -e "$data/$o/${p}_$o.ds" ] || continue
            n=$((n + 1)); list+="$n $o $p"$'\n'
        done
    done
    [ $n -gt 0 ] || { echo "xspec_$name.xcm: no spectra, not written"; return; }
    {
        printf '# XSPEC: load %d grouped spectra (%s), written by make_xspec.sh %s\n' "$n" "$*" "$(date '+%Y-%m-%d %H:%M')"
        printf '# Run: xspec - %s   (or "@%s" at the XSPEC prompt)\n' "$out" "$out"
        echo '# Each spectrum has its own data group (spectrum number = group number):'
        while read -r i o p; do [ -n "$i" ] && printf '#   %2d  %s %s\n' "$i" "$o" "$p"; done <<< "$list"
        echo
        echo 'set emin 0.199  ;# keV, lower end of the fitted range (just outside 0.2, so the first group stays)'
        echo 'set emax 12.001 ;# keV, upper end; a group that crosses either end is dropped whole'
        echo
        echo 'query yes'
        echo 'data none'
        while read -r i o p; do
            [ -n "$i" ] || continue
            printf 'cd %s\n' "$data/$o"
            printf 'data %d:%d %s_%s.ds\n' "$i" "$i" "$p" "$o"
        done <<< "$list"
        printf 'cd %s\n\n' "$data"
        echo 'ignore bad'
        printf 'ignore 1-%d:**-$emin $emax-**\n' "$n"
        echo 'setplot energy'
        echo 'cpd /xs'
        echo 'plot ldata'
    } > "$out"
    echo "$out: $n spectra"
}

write all pn mos1 mos1u mos2 mos2u
write pn pn
write mos mos1 mos1u mos2 mos2u
