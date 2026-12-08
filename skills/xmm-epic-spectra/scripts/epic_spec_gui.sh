#!/usr/bin/env bash
# Usage: epic_spec_gui.sh [DATADIR]
# Opens the parameter form (epic_spec_form.tcl) for the observation folders in DATADIR (default: the current
# directory); on Run, processes the ticked folders and instruments with epic_spec.sh in this terminal, one
# after another. Run it after emproc/epproc, in a shell where heainit + setsas are done (the form uses
# HEASoft's Tk). Parameters are kept in DATADIR/epic_spec.conf, logs and status.txt in DATADIR/epic_spec_logs.
# Exit status: that of epic_spec.sh, or 3 if the form was cancelled.
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
data=$(cd "${1:-.}" && pwd)
conf=$data/epic_spec.conf

wish=
for w in "${HEADAS:+$HEADAS/bin/wish8.6}" "${HEADAS:+$HEADAS/bin/wish}" wish8.6 wish; do
    [ -n "$w" ] && command -v "$w" >/dev/null && { wish=$w; break; }
done
[ -n "$wish" ] || { echo "no Tk wish found; run heainit first" >&2; exit 1; }

printf '\e[1;33mparameter form open; press Run there to start\e[0m\n'
"$wish" "$here/epic_spec_form.tcl" "$conf" "$data" || { echo "cancelled"; exit 3; }

folders=()
for o in $(sed -n 's/^FOLDERS=//p' "$conf"); do folders+=("$data/$o"); done
bash "$here/epic_spec.sh" "$conf" "$data/epic_spec_logs" "${folders[@]}"
