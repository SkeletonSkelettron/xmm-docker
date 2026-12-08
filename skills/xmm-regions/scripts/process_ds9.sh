#!/usr/bin/env bash
# Usage: [WAIT_PID=pid WAIT_FILE=path] process_ds9.sh LOGDIR FILE [FILE...]
# Opens each event file in ds9 from its own folder, one at a time, and waits until the ds9 window is
# closed, so the user can mark and save regions. Stops if ds9 fails. Progress goes to LOGDIR/status.txt:
# "<obsid> <file> rc=N" per file, "<obsid> FOLDER_DONE" per folder, and ALL_FINISHED at the end.
#   DS9_OPTS     ds9 options after the file (default: -scale log -bin factor 16 -cmap heat)
#   DS9_LIBPATH  LD_LIBRARY_PATH for ds9 (default: /usr/local/lib/ds9-compat if it exists, else empty;
#                ds9 never inherits SAS's libextra, whose old libstdc++ can break it)
#   WAIT_PID/WAIT_FILE  a ds9 left open by a previous run: wait for it to close first (used when a running
#                pass is replaced by a new one, e.g. to change DS9_OPTS mid-way)
logdir=$1; shift
mkdir -p "$logdir"
status=$logdir/status.txt   # appended to, so a replacement run keeps the earlier entries
read -r -a opts <<< "${DS9_OPTS:--scale log -bin factor 16 -cmap heat}"
libpath=${DS9_LIBPATH-}; [ -z "$libpath" ] && [ -d /usr/local/lib/ds9-compat ] && libpath=/usr/local/lib/ds9-compat
prev=

if [ -n "$WAIT_PID" ]; then
    printf '\n\e[1;33mwaiting for the open ds9 (%s) to be closed\e[0m\n' "$(basename "$WAIT_FILE")"
    while kill -0 "$WAIT_PID" 2>/dev/null; do sleep 1; done
    prev=$(basename "$(dirname "$WAIT_FILE")")
    echo "$prev $(basename "$WAIT_FILE") closed" >> "$status"
fi

for path in "$@"; do
    obs=$(basename "$(dirname "$path")")
    f=$(basename "$path")
    if [ "$obs" != "$prev" ]; then
        [ -n "$prev" ] && echo "$prev FOLDER_DONE" >> "$status"
        printf '\n\e[1;33m===== %s =====\e[0m\n' "$obs"
        prev=$obs
    fi
    cd "$(dirname "$path")" || { echo "$obs cd FAILED" >> "$status"; continue; }
    printf '\n\e[1;32m%s\e[0m \e[1;34m%s\e[0m λ ds9 %s %s\n' "$obs" "$(pwd)" "$f" "${opts[*]}"
    LD_LIBRARY_PATH="$libpath" ds9 "$f" "${opts[@]}"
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
