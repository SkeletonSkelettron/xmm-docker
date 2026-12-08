# Source from bash: HEASoft FTOOLS for the region scripts, non-interactive.
# Needs HEADAS (heainit, or exported in the shell rc). If XMM_SAS is set, SAS's libextra goes on
# LD_LIBRARY_PATH, which supplies libgfortran.so.5 where the system lacks it (e.g. inside a container).
# Parameter files live in ~/.cache/xmm-regions/pfiles, and FTOOLS never prompt.
: "${HEADAS:?set HEADAS (run heainit) before using these scripts}"
. "$HEADAS/headas-init.sh" >/dev/null 2>&1
if [ -n "$XMM_SAS" ] && [ -d "$XMM_SAS/libextra" ]; then export LD_LIBRARY_PATH="$XMM_SAS/libextra:$LD_LIBRARY_PATH"; fi
pfdir=${XDG_CACHE_HOME:-$HOME/.cache}/xmm-regions/pfiles
mkdir -p "$pfdir"
export PFILES="$pfdir;$HEADAS/syspfiles" HEADASNOQUERY= HEADASPROMPT=/dev/null
