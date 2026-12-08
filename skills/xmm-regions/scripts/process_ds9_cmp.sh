#!/usr/bin/env bash
# Usage: process_ds9_cmp.sh LOGDIR AUTODIR FILE [FILE...]
# Like process_ds9.sh, but loads the hand-made <inst>_{src,bkg}_<obsid>.reg (green) and
# AUTODIR/<obsid>/<inst>_{src,bkg}_<obsid>.reg (cyan) too, for a visual comparison. The user should not save
# regions in this pass: saving would write all four circles into one file.
# DS9_OPTS and DS9_LIBPATH as in process_ds9.sh.
logdir=$1; auto=$(cd "$2" && pwd); shift 2
mkdir -p "$logdir"
status=$logdir/status.txt
: > "$status"
read -r -a opts <<< "${DS9_OPTS:--scale log -bin factor 16 -cmap heat}"
libpath=${DS9_LIBPATH-}; [ -z "$libpath" ] && [ -d /usr/local/lib/ds9-compat ] && libpath=/usr/local/lib/ds9-compat
prev=

for path in "$@"; do
    obs=$(basename "$(dirname "$path")")
    f=$(basename "$path")
    case $f in
        *_EPN_*)    inst=pn ;;
        *_EMOS1_S*) inst=mos1 ;;
        *_EMOS1_U*) inst=mos1u ;;
        *_EMOS2_S*) inst=mos2 ;;
        *_EMOS2_U*) inst=mos2u ;;
        *) continue ;;
    esac
    if [ "$obs" != "$prev" ]; then
        [ -n "$prev" ] && echo "$prev FOLDER_DONE" >> "$status"
        printf '\n\e[1;33m===== %s =====\e[0m\n' "$obs"
        prev=$obs
    fi
    cd "$(dirname "$path")" || { echo "$obs cd FAILED" >> "$status"; continue; }
    regs=()
    for r in "${inst}_src_$obs.reg" "${inst}_bkg_$obs.reg" "$auto/$obs/${inst}_src_$obs.reg" "$auto/$obs/${inst}_bkg_$obs.reg"; do
        [ -e "$r" ] && regs+=(-regions load "$r")
    done
    printf '\n\e[1;32m%s\e[0m \e[1;34m%s\e[0m λ ds9 %s %s %s\n' "$obs" "$(pwd)" "$f" "${opts[*]}" "${regs[*]}"
    LD_LIBRARY_PATH="$libpath" ds9 "$f" "${opts[@]}" "${regs[@]}"
    rc=$?
    echo "$obs $f rc=$rc" >> "$status"
    if [ "$rc" -ne 0 ]; then
        echo "STOPPED: ds9 failed on $obs/$f" >> "$status"
        printf '\e[1;31mds9 failed (rc=%s), stopping\e[0m\n' "$rc"
        exit "$rc"
    fi
done

[ -n "$prev" ] && echo "$prev FOLDER_DONE" >> "$status"
printf '\n\e[1;33m===== DONE =====\e[0m\n'
echo ALL_FINISHED >> "$status"
