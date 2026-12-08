#!/usr/bin/env bash
# Usage: stop_run.sh
# Stops a running epic_spec.sh (all its parallel folder jobs) and everything it started. The whole process
# tree is frozen first (SIGSTOP), so nothing new can start while it is collected (epiclccorr, for example, runs
# its own arfgen), then killed. Only "bash .../epic_spec.sh ..." processes count, never this script or its
# parents (a shell whose command line merely mentions epic_spec.sh must not be frozen). The runner window stays
# open and goes on with the next queued job, if any.
desc() { local c; for c in $(pgrep -P "$1"); do echo "$c"; desc "$c"; done; }

mine=" "; p=$$
while [ "${p:-0}" -gt 1 ]; do mine+="$p "; p=$(ps -o ppid= -p "$p" | tr -d ' '); done
top=
for p in $(pgrep -f '^([^ ]*/)?bash [^ ]*epic_spec\.sh '); do [[ $mine == *" $p "* ]] || top+=" $p"; done
[ -n "$top" ] || { echo "no epic_spec.sh running"; exit 0; }

all="$top "
kill -STOP $top
while :; do          # freeze descendants until no new ones appear
    new=
    for p in $all; do
        for c in $(desc "$p"); do [[ $all$new == *" $c "* || $mine == *" $c "* ]] || new+=" $c "; done
    done
    [ -z "$new" ] && break
    kill -STOP $new 2>/dev/null
    all+="$new"
done
ps -o pid=,args= -p "$(echo $all | tr ' ' ',')" | cut -c1-120
kill -KILL $all 2>/dev/null
sleep 1
left=$(for p in $all; do kill -0 "$p" 2>/dev/null && echo "$p"; done)
[ -z "$left" ] && echo "stopped" || { echo "still running: $left" >&2; exit 1; }
