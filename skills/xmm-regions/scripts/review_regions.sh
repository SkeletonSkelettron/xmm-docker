#!/usr/bin/env bash
# Usage: review_regions.sh LOGDIR FOLDER [FOLDER...]
# Shows the src/bkg regions for review: one ds9 window per observation folder, with every *ImagingEvts.ds
# (EPN, EMOS1, EMOS2, S before U) in its own tiled frame and its <inst>_{src,bkg}_<obsid>.reg loaded, then waits
# until the window is closed before opening the next folder. Viewing only: the user should not save regions
# here, since a save writes all circles of a frame into one file. Progress goes to LOGDIR/status.txt:
# "<obsid> <insts> rc=N" and "<obsid> FOLDER_DONE" per folder, ALL_FINISHED at the end.
# DS9_OPTS (applied to every frame) and DS9_LIBPATH as in process_ds9.sh.
logdir=$1; shift
mkdir -p "$logdir"
status=$logdir/status.txt
: > "$status"
read -r -a opts <<< "${DS9_OPTS:--scale log -bin factor 16 -cmap heat}"
libpath=${DS9_LIBPATH-}; [ -z "$libpath" ] && [ -d /usr/local/lib/ds9-compat ] && libpath=/usr/local/lib/ds9-compat
shopt -s nullglob

for dir in "$@"; do
    obs=$(basename "$dir")
    cd "$dir" || { echo "$obs cd FAILED" >> "$status"; continue; }
    args=() shown=
    for p in EPN EMOS1 EMOS2; do
        for f in *_${p}_*ImagingEvts.ds; do
            case $f in
                *_EPN_*)    inst=pn ;;
                *_EMOS1_S*) inst=mos1 ;;
                *_EMOS1_U*) inst=mos1u ;;
                *_EMOS2_S*) inst=mos2 ;;
                *_EMOS2_U*) inst=mos2u ;;
            esac
            [ ${#args[@]} -gt 0 ] && args+=(-frame new)
            args+=("$f" "${opts[@]}")
            for r in "${inst}_src_$obs.reg" "${inst}_bkg_$obs.reg"; do [ -e "$r" ] && args+=(-regions load "$r"); done
            shown+=" $inst"
        done
    done
    [ ${#args[@]} -gt 0 ] || { echo "$obs no event files" >> "$status"; continue; }
    args+=(-tile yes -frame first)
    printf '\n\e[1;33m===== %s:%s =====\e[0m\n' "$obs" "$shown"
    printf '\e[1;32m%s\e[0m \e[1;34m%s\e[0m λ ds9 %s\n' "$obs" "$PWD" "${args[*]}"
    LD_LIBRARY_PATH="$libpath" ds9 "${args[@]}"
    rc=$?
    echo "$obs$shown rc=$rc" >> "$status"
    if [ "$rc" -ne 0 ]; then
        echo "STOPPED: ds9 failed on $obs" >> "$status"
        printf '\e[1;31mds9 failed (rc=%s), stopping\e[0m\n' "$rc"
        exit "$rc"
    fi
    echo "$obs FOLDER_DONE" >> "$status"
done

printf '\n\e[1;33m===== DONE =====\e[0m\n'
echo ALL_FINISHED >> "$status"
